#include <QDirIterator>
#include <QJsonDocument>
#include <QJsonObject>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QRegularExpression>
#include <QTemporaryDir>
#include <QtTest>

#include "backend.h"
#include "theme.h"
#include "translator.h"

class OmamarkTests : public QObject {
    Q_OBJECT

private slots:
    void initTestCase() { QQuickStyle::setStyle("Material"); }

    void init()
    {
        m_dir.reset(new QTemporaryDir);
        write(log(), "");
        qputenv("FAKE_LOG", log().toUtf8());
        qputenv("FAKE_SECONDS", "0.3");
    }

    void statusIsRead()
    {
        Backend backend(core());
        QSignalSpy spy(&backend, &Backend::statusChanged);
        backend.setLanguage("en");
        QVERIFY(spy.wait());
        QCOMPARE(backend.status()["results"].toList().size(), 1);
    }

    void failedSetupSaysWhy()
    {
        Backend backend(core());
        backend.setup("training");
        QTRY_VERIFY(!backend.busy());
        QCOMPARE(backend.error(), QString("No room for this"));
        backend.clearError();
        QVERIFY(backend.error().isEmpty());
    }

    void stoppingIsNoError()
    {
        qputenv("FAKE_SECONDS", "30");
        Backend backend(core());
        backend.run({"coding"});
        QTRY_COMPARE(backend.percent(), 40);
        QCOMPARE(backend.profile(), QString("Programming"));
        backend.cancel();
        QTRY_VERIFY(!backend.busy());
        QVERIFY(backend.error().isEmpty());
    }

    void missingScriptIsReported()
    {
        Backend backend(m_dir->filePath("nothing"));
        backend.refresh();
        QTRY_VERIFY(!backend.error().isEmpty());
    }

    // The real window: measure from the keyboard, see the new result, compare.
    void windowMeasuresAndCompares()
    {
        write(m_dir->filePath("language"), "en\n");
        Translator translator(m_dir->filePath("language"));
        Theme theme(m_dir->path());
        Backend backend(core());
        QQmlApplicationEngine engine;
        QStringList warnings;
        connect(&engine, &QQmlEngine::warnings, this, [&](const QList<QQmlError> &list) {
            for (const auto &e : list) warnings << e.toString();
        });
        engine.rootContext()->setContextProperty("translator", &translator);
        engine.rootContext()->setContextProperty("theme", &theme);
        engine.rootContext()->setContextProperty("backend", &backend);
        engine.load(QUrl("qrc:/Main.qml"));
        QVERIFY(!engine.rootObjects().isEmpty());
        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst());
        window->requestActivate();
        QVERIFY(QTest::qWaitForWindowActive(window));
        backend.refresh();
        // Only what this PC can run, and what isn't on request, is picked.
        QTRY_COMPARE(window->property("selected").toStringList(), QStringList{"coding"});

        QTest::keyClick(window, Qt::Key_2); // PyTorch is missing
        QTest::keyClick(window, Qt::Key_3);
        QCOMPARE(window->property("selected").toStringList(), (QStringList{"coding", "battery"}));
        QTest::keyClick(window, Qt::Key_3);

        QTest::keyClick(window, Qt::Key_Space);
        QTRY_VERIFY(backend.busy());
        QTRY_COMPARE(window->property("resultId").toString(), QString("new"));
        QVERIFY(read(log()).contains("run --events --force coding\n"));

        QTest::keyClick(window, Qt::Key_C);
        QCOMPARE(window->property("baselineId").toString(), QString("old"));
        QTest::keyClick(window, Qt::Key_Left);
        QCOMPARE(window->property("resultId").toString(), QString("old"));
        QTest::keyClick(window, Qt::Key_Question);
        QVERIFY(window->property("helpVisible").toBool());
        QTest::keyClick(window, Qt::Key_Escape);
        QVERIFY(!window->property("helpVisible").toBool());
        QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
    }

    void themeFallsBackAndFollows()
    {
        Theme theme(m_dir->path());
        QCOMPARE(theme.accent(), QString("#FFD60A"));
        QDir(m_dir->path()).mkpath("theme");
        write(m_dir->filePath("theme/colors.toml"), "accent = \"#112233\"\n");
        QTRY_COMPARE(theme.accent(), QString("#112233"));
        QCOMPARE(theme.accentForeground(), QString("white"));
    }

    void germanCatalogLoads()
    {
        write(m_dir->filePath("language"), "de\n");
        Translator translator(m_dir->filePath("language"));
        QCOMPARE(translator.translate("Main", "Measure"), QString("Messen"));
    }

    // Every string the sources translate is in every catalog, and nothing else.
    void catalogsAreComplete()
    {
        QSet<QString> used;
        const QRegularExpression call("\\b(?:qsTr|tr)\\(\"((?:[^\"\\\\]|\\\\.)*)\"");
        QDirIterator files(QString(SOURCE_DIR) + "/src", {"*.qml", "*.cpp"}, QDir::Files);
        while (files.hasNext())
            for (auto i = call.globalMatch(read(files.next())); i.hasNext();)
                used << i.next().captured(1);
        QVERIFY(used.size() > 20);
        for (const char *name : {"en", "de"}) {
            const auto keys = QJsonDocument::fromJson(read(QString(":/i18n/%1.json").arg(name)).toUtf8()).object().keys();
            const QSet<QString> listed(keys.begin(), keys.end());
            QCOMPARE((used - listed).values(), QStringList());
            QCOMPARE((listed - used).values(), QStringList());
        }
    }

private:
    QString core() const { return QString(SOURCE_DIR) + "/tests/fake_core.py"; }
    QString log() const { return m_dir->filePath("log"); }
    static void write(const QString &path, const QByteArray &contents)
    {
        QFile file(path);
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.write(contents);
    }
    static QString read(const QString &path)
    {
        QFile file(path);
        return file.open(QIODevice::ReadOnly) ? QString::fromUtf8(file.readAll()) : QString();
    }

    QScopedPointer<QTemporaryDir> m_dir;
};

QTEST_MAIN(OmamarkTests)
#include "omamark_tests.moc"
