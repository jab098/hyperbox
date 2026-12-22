// Diagnostic only: exercise the same existing native scene-graph mask selection
// as the proposed patch, without changing Qt's font engine or QML components.
#include <QGuiApplication>
#include <QQuickView>
#include <QQuickItem>
#include <QQmlContext>
#include <QFontDatabase>
#include <QTextLayout>
#include <QJsonArray>
#include <QJsonObject>
#include <QJsonDocument>
#include <QFile>
#include <QDir>
#include <QTimer>
#include <QElapsedTimer>
#include <QMutex>
#include <QMutexLocker>
#include <QSGNode>
#include <QtQuick/private/qquickwindow_p.h>
#include <QtQuick/private/qsgcontext_p.h>
#include <QtQuick/private/qsgadaptationlayer_p.h>
#include <QtGui/private/qrawfont_p.h>
#include <QtGui/private/qfontengine_p.h>
#ifdef Q_OS_WIN
#include <QtGui/private/qpaintengine_raster_p.h>
#include <windows.h>
#endif
#include <algorithm>
#include <atomic>

static bool policy = false;
static std::atomic<int> nativeRuns{0}, grayRuns{0}, colorRuns{0};
static QMutex elapsedLock;
static QList<double> uploadMilliseconds;

class NativeText : public QQuickItem
{
    Q_OBJECT
    Q_PROPERTY(QString text MEMBER text NOTIFY changed)
    Q_PROPERTY(QFont font MEMBER font NOTIFY changed)
    Q_PROPERTY(QColor ink MEMBER ink NOTIFY changed)
public:
    NativeText() {
        setFlag(ItemHasContents);
        connect(this, &NativeText::changed, this, [this] { update(); });
    }
signals:
    void changed();
private:
    QString text;
    QFont font;
    QColor ink = Qt::white;
    QSGNode *updatePaintNode(QSGNode *oldNode, UpdatePaintNodeData *) override
    {
        delete oldNode;
        auto root = new QSGNode;
        if (text.isEmpty())
            return root;
        // Same QTextLayout/QGlyphRun and native QSGGlyphNode in both conditions.
        QTextLayout layout(text, font);
        layout.beginLayout();
        QTextLine line = layout.createLine();
        line.setLineWidth(std::max<qreal>(1, width()));
        layout.endLayout();
        if (!line.isValid())
            return root;
        QSGRenderContext *rc = QQuickWindowPrivate::get(window())->context;
        for (const QGlyphRun &run : layout.glyphRuns()) {
            const QRawFont raw = run.rawFont();
            const QFontEngine *engine = QRawFontPrivate::get(raw)->fontEngine;
            auto node = rc->sceneGraphContext()->createGlyphNode(rc, QSGTextNode::NativeRendering);
            ++nativeRuns;
            if (engine->glyphFormat == QFontEngine::Format_ARGB)
                ++colorRuns;
#ifdef Q_OS_WIN
            if (policy && engine->type() == QFontEngine::DirectWrite
                && engine->glyphFormat == QFontEngine::Format_None
                && !QRasterPaintEngine::clearTypeFontsEnabled()) {
                node->setPreferredAntialiasingMode(QSGGlyphNode::GrayAntialiasing);
                ++grayRuns;
            }
#endif
            node->setGlyphs(QPointF(0, raw.ascent()), run);
            node->setStyle(QQuickText::Normal);
            node->setColor(ink);
            QElapsedTimer timer;
            timer.start();
            node->update();
            const double elapsed = timer.nsecsElapsed() / 1e6;
            {
                QMutexLocker locker(&elapsedLock);
                uploadMilliseconds.append(elapsed);
            }
            root->appendChildNode(node);
        }
        return root;
    }
};
static QJsonObject summary(QList<double> values)
{
    if (values.isEmpty()) return {};
    std::sort(values.begin(), values.end());
    double sum = 0;
    for (double v : values) sum += v;
    return {{"count", values.size()}, {"mean_ms", sum / values.size()},
            {"p50_ms", values[values.size()/2]},
            {"p95_ms", values[std::min<qsizetype>(values.size()-1, values.size()*95/100)]},
            {"max_ms", values.last()}};
}
static QJsonArray metrics()
{
    QJsonArray result;
    const QStringList strings = {QStringLiteral("Drafts Inbox"), QStringLiteral("Café naïve fi ffi"),
        QString::fromUtf8("العربية עברית हिन्दी 日本語 中文 한글"),
        QString::fromUtf8("Emoji 😊 👍🏽 ♥️ 👨‍👩‍👧‍👦"), QStringLiteral("0123456789")};
    for (const QString &family : {QStringLiteral("Geist"), QStringLiteral("Segoe UI"),
                                  QStringLiteral("Arial"), QStringLiteral("Times New Roman"),
                                  QStringLiteral("Consolas"), QStringLiteral("Segoe UI Emoji")}) {
        QFont font(family);
        font.setPixelSize(13);
        for (const QString &text : strings) {
            QTextLayout layout(text, font);
            layout.beginLayout();
            QTextLine line = layout.createLine();
            line.setLineWidth(1000);
            layout.endLayout();
            QJsonArray glyphRuns, cursorPositions;
            for (const QGlyphRun &glyphRun : layout.glyphRuns()) {
                QJsonArray indexes, positions;
                for (quint32 g : glyphRun.glyphIndexes()) indexes.append(static_cast<int>(g));
                for (auto p : glyphRun.positions()) positions.append(QJsonArray{p.x(),p.y()});
                QRawFont raw = glyphRun.rawFont();
                const auto engine = QRawFontPrivate::get(raw)->fontEngine;
                glyphRuns.append(QJsonObject{{"family",raw.familyName()}, {"style",raw.styleName()},
                                             {"format",engine->glyphFormat},{"glyphs",indexes},{"positions",positions}});
            }
            for (int n=0; n<=text.size(); ++n) cursorPositions.append(line.cursorToX(n));
            result.append(QJsonObject{{"family",family},{"text",text},{"width",line.naturalTextWidth()},
                                      {"ascent",line.ascent()},{"descent",line.descent()},
                                      {"cursor_positions",cursorPositions},{"runs",glyphRuns}});
        }
    }
    return result;
}
int main(int argc, char **argv)
{
#ifdef Q_OS_WIN
    if (argc != 7) return 2;
    DEVMODEW display{};
    display.dmSize = sizeof(display);
    if (EnumDisplaySettingsW(nullptr, ENUM_CURRENT_SETTINGS, &display)
        && display.dmPelsWidth < 1600) {
        display.dmPelsWidth = 1920;
        display.dmPelsHeight = 1080;
        display.dmFields = DM_PELSWIDTH | DM_PELSHEIGHT;
        ChangeDisplaySettingsW(&display, 0);
    }
    const UINT desired = QString::fromLocal8Bit(argv[4]) == "on" ? 2 : 1;
    if (!SystemParametersInfoW(SPI_SETFONTSMOOTHING, 1, nullptr, SPIF_UPDATEINIFILE|SPIF_SENDCHANGE)
        || !SystemParametersInfoW(SPI_SETFONTSMOOTHINGTYPE, 0,
                                 reinterpret_cast<PVOID>(static_cast<UINT_PTR>(desired)),
                                 SPIF_UPDATEINIFILE|SPIF_SENDCHANGE))
        return 3;
    UINT smoothing = 0;
    if (!SystemParametersInfoW(SPI_GETFONTSMOOTHINGTYPE,0,&smoothing,0) || smoothing != desired)
        return 4;
#else
    if (argc != 7) return 2;
    const int smoothing = -1;
#endif
    policy = QString::fromLocal8Bit(argv[2]) == "policy";
    QGuiApplication app(argc, argv);
    QDir fonts(QString::fromLocal8Bit(argv[5]));
    for (const QString &file : fonts.entryList({"Geist-*.ttf"})) {
        if (QFontDatabase::addApplicationFont(fonts.absoluteFilePath(file)) < 0) return 5;
    }
    qmlRegisterType<NativeText>("Probe",1,0,"NativeText");
    QQuickView view;
    const QString mode = QString::fromLocal8Bit(argv[3]);
    view.rootContext()->setContextProperty("isBench", mode == "bench");
    view.setSource(QUrl::fromLocalFile(QString::fromLocal8Bit(argv[1])));
    if (!view.rootObject()) return 6;
    view.show();
    const QString output = QString::fromLocal8Bit(argv[6]);
    const QJsonArray layoutMetrics = metrics();
    QList<double> frames;
    QElapsedTimer frameTimer;
    bool recording = false;
    QObject::connect(&view, &QQuickWindow::frameSwapped, &app, [&] {
        if (recording) {
            if (frameTimer.isValid()) frames.append(frameTimer.nsecsElapsed()/1e6);
            frameTimer.restart();
        }
    }, Qt::QueuedConnection);
    QTimer::singleShot(1400, &app, [&] {
        if (mode == "bench") {
            nativeRuns = grayRuns = colorRuns = 0;
            {
                QMutexLocker locker(&elapsedLock);
                uploadMilliseconds.clear();
            }
            recording = true;
            QMetaObject::invokeMethod(view.rootObject(), "start");
        } else {
            const QImage im = view.grabWindow();
            if (im.isNull() || !im.save(output + ".png")) { app.exit(7); return; }
        }
        QTimer::singleShot(mode == "bench" ? 5500 : 1, &app, [&]{
            recording = false;
            QJsonObject result{{"qt",qVersion()}, {"smoothing",static_cast<int>(smoothing)},
                               {"policy",policy},{"mode",mode},{"dpr",view.devicePixelRatio()},
                               {"graphics_api",int(view.rendererInterface()->graphicsApi())},
                               {"native_runs",nativeRuns.load()}, {"gray_runs",grayRuns.load()},
                               {"color_runs",colorRuns.load()}, {"metrics",layoutMetrics},
                               {"frames",summary(frames)}};
            {
                QMutexLocker locker(&elapsedLock);
                result["glyph_node_update"] = summary(uploadMilliseconds);
            }
            QFile file(output + ".json");
            if (!file.open(QIODevice::WriteOnly)) { app.exit(8); return; }
            file.write(QJsonDocument(result).toJson());
            app.quit();
        });
    });
    return app.exec();
}
#include "main.moc"
