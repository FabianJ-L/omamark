// omamark — find out what a PC is good at.

#include <QGuiApplication>
#include <QIcon>
#include <QKeySequence>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QTimer>
#include <QUrl>
#include <cstdio>
#include <cstring>
#include <unistd.h>
#include <vector>

#include "backend.h"
#include "theme.h"
#include "translator.h"

namespace {

// `omamark run` and the other commands belong to the script. It takes this
// process over, so it works without a display and exits with its own code.
int runCommand(int argc, char *argv[]) {
    QByteArray core;
    {
        QCoreApplication app(argc, argv);
        core = Backend::findCore().toLocal8Bit();
    }
    if (core.isEmpty()) {
        fprintf(stderr, "omamark: its script is missing, please install omamark again\n");
        return 1;
    }
    QByteArray python = "python3";
    std::vector<char *> arguments{python.data(), core.data()};
    for (int i = 1; i < argc; ++i)
        arguments.push_back(argv[i]);
    arguments.push_back(nullptr);
    execvp(python.constData(), arguments.data());
    perror("omamark: python3");
    return 1;
}

// `omarchy agent look app` sets these to see the window without a display.
void screenshotWhenAsked(QGuiApplication &app, QQmlApplicationEngine &engine) {
    const QString shot = qEnvironmentVariable("OMARCHY_LOOK_SCREENSHOT");
    if (shot.isEmpty())
        return;
    auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst());
    const QStringList size = qEnvironmentVariable("OMARCHY_LOOK_SIZE").split('x');
    if (size.size() == 2)
        window->resize(size[0].toInt(), size[1].toInt());
    const QStringList keys = qEnvironmentVariable("OMARCHY_LOOK_KEYS").split(' ', Qt::SkipEmptyParts);
    // Reading the machine takes the script a moment over a second.
    const int ready = 3500;
    for (int i = 0; i < keys.size(); ++i)
        QTimer::singleShot(ready + i * 300, &app, [window, key = QKeySequence(keys[i])] {
            for (QObject *shortcut : window->findChildren<QObject *>())
                if (qstrcmp(shortcut->metaObject()->className(), "QQuickShortcut") == 0
                    && shortcut->property("enabled").toBool()
                    && QKeySequence(shortcut->property("sequence").toString()) == key) {
                    QMetaObject::invokeMethod(shortcut, "activated");
                    break;
                }
        });
    QTimer::singleShot(ready + int(keys.size()) * 300 + 1000, &app, [window, shot] {
        window->grabWindow().save(shot);
        QCoreApplication::quit();
    });
}

} // namespace

int main(int argc, char *argv[]) {
    if (argc > 1 && std::strcmp(argv[1], "open") != 0)
        return runCommand(argc, argv);

    QGuiApplication app(argc, argv);
    app.setApplicationName("omamark");
    app.setApplicationVersion("0.1.0");

    // Matches the window to omamark.desktop, so the compositor (Wayland
    // app_id) and the launcher pick up the installed icon.
    app.setDesktopFileName("omamark");
    app.setWindowIcon(QIcon::fromTheme("omamark"));

    // Installed before anything is translated, and every qsTr() binding is
    // re-evaluated when the Omarchy language changes.
    Translator translator;
    app.installTranslator(&translator);

    QQuickStyle::setStyle("Material");
    // A see-through window background, so Hyprland's blur shows behind the
    // app the way it does behind the terminal.
    QQuickWindow::setDefaultAlphaBuffer(true);
    Theme theme;
    Backend backend(Backend::findCore());
    backend.setLanguage(translator.language());

    QQmlApplicationEngine engine;
    QObject::connect(&translator, &Translator::changed, &engine, &QQmlEngine::retranslate);
    // The script translates the names of its tests, so it has to know too.
    QObject::connect(&translator, &Translator::changed, &backend,
                     [&] { backend.setLanguage(translator.language()); });
    engine.rootContext()->setContextProperty("translator", &translator);
    engine.rootContext()->setContextProperty("theme", &theme);
    engine.rootContext()->setContextProperty("backend", &backend);
    engine.load(QUrl("qrc:/Main.qml"));
    if (engine.rootObjects().isEmpty())
        return 1;
    screenshotWhenAsked(app, engine);
    return app.exec();
}
