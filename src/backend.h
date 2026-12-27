#pragma once

#include <QObject>
#include <QProcess>
#include <QUrl>
#include <QVariantMap>

// Runs the omamark command in the background and holds what it reports. The
// command does all the measuring, so the terminal and the window never
// disagree.
class Backend : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap status READ status NOTIFY statusChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(QString job READ job NOTIFY busyChanged)
    Q_PROPERTY(QString profile READ profile NOTIFY progressChanged)
    Q_PROPERTY(QString step READ step NOTIFY progressChanged)
    Q_PROPERTY(int percent READ percent NOTIFY progressChanged)
    Q_PROPERTY(QString error READ error NOTIFY errorChanged)

public:
    explicit Backend(const QString &core, QObject *parent = nullptr);
    ~Backend() override;

    // The script next to a development build, or the installed one.
    static QString findCore();

    QVariantMap status() const { return m_status; }
    bool busy() const { return m_job.state() != QProcess::NotRunning; }
    QString job() const { return m_kind; }
    QString profile() const { return m_profile; }
    QString step() const { return m_step; }
    int percent() const { return m_percent; }
    QString error() const { return m_error; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void run(const QStringList &profiles);
    Q_INVOKABLE void setup(const QString &profile);
    Q_INVOKABLE void importFiles(const QList<QUrl> &files);
    Q_INVOKABLE void cancel();
    Q_INVOKABLE void openFolder();
    Q_INVOKABLE void clearError();
    void setLanguage(const QString &language);

signals:
    void statusChanged();
    void busyChanged();
    void progressChanged();
    void errorChanged();
    void saved(const QString &id);

private:
    void start(const QString &kind, const QStringList &arguments);
    void readEvents();
    void setError(const QString &text);
    QProcessEnvironment environment() const;

    QString m_core, m_language, m_kind, m_profile, m_step, m_error;
    int m_percent = -1;
    bool m_cancelled = false, m_refreshAgain = false;
    QVariantMap m_status;
    QProcess m_job, m_query;
};
