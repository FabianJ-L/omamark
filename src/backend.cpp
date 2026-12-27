#include "backend.h"

#include <QCoreApplication>
#include <QDesktopServices>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <csignal>

Backend::Backend(const QString &core, QObject *parent) : QObject(parent), m_core(core) {
    connect(&m_job, &QProcess::readyReadStandardOutput, this, &Backend::readEvents);
    connect(&m_job, &QProcess::stateChanged, this, &Backend::busyChanged);
    connect(&m_job, &QProcess::errorOccurred, this, [this](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart)
            setError(m_job.errorString());
    });
    connect(&m_job, &QProcess::finished, this, [this](int code, QProcess::ExitStatus status) {
        readEvents();
        if ((code != 0 || status != QProcess::NormalExit) && !m_cancelled) {
            // The last line says what went wrong; before it may be a tool's own output.
            const auto lines = QString::fromUtf8(m_job.readAllStandardError()).trimmed().split('\n');
            setError(lines.last().isEmpty() ? tr("The measurement stopped unexpectedly.") : lines.last());
        }
        refresh();
    });
    connect(&m_query, &QProcess::errorOccurred, this, [this](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart)
            setError(m_query.errorString());
    });
    connect(&m_query, &QProcess::finished, this, [this](int code) {
        const auto document = QJsonDocument::fromJson(m_query.readAllStandardOutput());
        if (code != 0 || !document.isObject()) {
            const auto lines = QString::fromUtf8(m_query.readAllStandardError()).trimmed().split('\n');
            setError(lines.last());
        } else {
            m_status = document.object().toVariantMap();
            emit statusChanged();
        }
        if (m_refreshAgain) {
            m_refreshAgain = false;
            refresh();
        }
    });
}

Backend::~Backend() {
    m_job.disconnect(this);
    m_query.disconnect(this);
    if (busy()) {
        // An interrupt lets the script stop its tools and delete its test file.
        ::kill(static_cast<pid_t>(m_job.processId()), SIGINT);
        m_job.waitForFinished(5000);
    }
    if (m_query.state() != QProcess::NotRunning) {
        m_query.kill();
        m_query.waitForFinished(1000);
    }
}

QString Backend::findCore() {
    const QString own = qEnvironmentVariable("OMAMARK_CORE");
    for (const QString &path : {own, QCoreApplication::applicationDirPath() + "/../omamark",
                                QStringLiteral("/usr/share/omamark/omamark")})
        if (!path.isEmpty() && QFileInfo(path).isFile())
            return QFileInfo(path).canonicalFilePath();
    return {};
}

QProcessEnvironment Backend::environment() const {
    auto environment = QProcessEnvironment::systemEnvironment();
    environment.insert("OMAMARK_LANG", m_language);
    environment.insert("PYTHONDONTWRITEBYTECODE", "1");
    return environment;
}

void Backend::setLanguage(const QString &language) {
    m_language = language;
    refresh();
}

void Backend::refresh() {
    // While measuring, asking would take CPU time away from the test; the end
    // of the job refreshes anyway.
    if (busy())
        return;
    if (m_query.state() != QProcess::NotRunning) {
        m_refreshAgain = true;
        return;
    }
    m_query.setProcessEnvironment(environment());
    m_query.start("python3", {m_core, "status"});
}

void Backend::start(const QString &kind, const QStringList &arguments) {
    if (busy())
        return;
    clearError();
    m_kind = kind;
    m_profile.clear();
    m_step.clear();
    m_percent = -1;
    m_cancelled = false;
    emit progressChanged();
    m_job.setProcessEnvironment(environment());
    m_job.start("python3", QStringList{m_core} + arguments);
}

// The window has already shown what would distort the results.
void Backend::run(const QStringList &profiles) {
    if (!profiles.isEmpty())
        start("run", QStringList{"run", "--events", "--force"} + profiles);
}

// The button that calls this names the size of the download.
void Backend::setup(const QString &profile) { start("setup", {"setup", "--events", "--yes", profile}); }

void Backend::importFiles(const QList<QUrl> &files) {
    QStringList paths;
    for (const QUrl &file : files)
        if (file.isLocalFile())
            paths << file.toLocalFile();
    if (!paths.isEmpty())
        start("import", QStringList{"import", "--events", "--"} + paths);
}

void Backend::cancel() {
    if (!busy())
        return;
    m_cancelled = true;
    ::kill(static_cast<pid_t>(m_job.processId()), SIGINT);
}

void Backend::openFolder() {
    QDesktopServices::openUrl(QUrl::fromLocalFile(m_status.value("home").toString() + "/results"));
}

void Backend::clearError() { setError({}); }

void Backend::setError(const QString &text) {
    if (text == m_error)
        return;
    m_error = text;
    emit errorChanged();
}

void Backend::readEvents() {
    while (m_job.canReadLine()) {
        const auto event = QJsonDocument::fromJson(m_job.readLine()).object();
        const QString kind = event.value("event").toString();
        if (kind == "profile") {
            m_profile = event.value("title").toString();
            m_step.clear();
            m_percent = -1;
        } else if (kind == "step") {
            m_step = event.value("text").toString();
            m_percent = -1;
        } else if (kind == "progress") {
            m_percent = event.value("percent").toInt(-1);
        } else if (kind == "saved") {
            emit saved(event.value("id").toString());
            continue;
        } else {
            continue;
        }
        emit progressChanged();
    }
}
