// cliphist stores the main entry. Keep extra formats alongside its database.
#include <QClipboard>
#include <QCryptographicHash>
#include <QDir>
#include <QGuiApplication>
#include <QJsonDocument>
#include <QJsonObject>
#include <QMimeData>
#include <QMimeDatabase>
#include <QProcess>
#include <QSaveFile>
#include <QSocketNotifier>
#include <QStandardPaths>
#include <QTextDocumentFragment>
#include <iostream>

static QByteArray history(QStringList args, const QByteArray &input = {}) {
    QProcess p;
    p.start("cliphist", args);
    if (!input.isEmpty()) p.write(input);
    p.closeWriteChannel();
    if (!p.waitForFinished(4000) || p.exitStatus() || p.exitCode())
        throw "Clipboard history unavailable";
    return p.readAllStandardOutput();
}

static QByteArray digest(const QByteArray &data) {
    return QCryptographicHash::hash(data, QCryptographicHash::Sha256).toHex();
}

// Entries can disappear through deduplication, eviction or external deletion.
static QString pruneFormats(const QDir &extras) {
    const auto lines = history({"list"}).split('\n');
    QSet<QString> live;
    for (const auto &line : lines) live.insert(QString::fromLatin1(line.split('\t').first()));
    for (const auto &file : extras.entryList(QDir::Files))
        if (!live.contains(file)) QFile::remove(extras.filePath(file));
    return QString::number(lines.first().split('\t').first().toULongLong());
}

static void capture(const QMimeData *mime, QDir &extras) {
    if (!mime || mime->hasFormat("x-kde-passwordManagerHint")
              || mime->hasFormat("application/x-keepassxc")) return;
    QByteArray data = mime->text().toUtf8();
    QJsonObject rich;
    for (const auto &format : mime->formats()) {
        const auto type = format.section(';', 0, 0).toLower();
        if (type == "text/html" || type == "text/rtf" || type == "application/rtf"
                || type == "text/uri-list" || (type == "image/png" && !data.isEmpty())) {
            const auto part = mime->data(format);
            if (type == "text/html" && (data.isEmpty() || data == part))
                data = QTextDocumentFragment::fromHtml(QString::fromUtf8(part)).toPlainText().toUtf8();
            if (!part.isEmpty() && part.size() <= 5000000)
                rich[type] = QString::fromLatin1(part.toBase64());
        }
    }
    if (data.isEmpty()) {
        for (const auto &type : mime->formats())
            if (type.startsWith("image/") && !(data = mime->data(type)).isEmpty()) break;
    }
    if (data.trimmed().isEmpty() || data.size() > 5000000) return;
    history({"store"}, data);
    if (rich.isEmpty() && extras.isEmpty(QDir::Files)) return;
    const auto id = pruneFormats(extras);
    if (rich.isEmpty() || history({"decode", id}) != data) return;
    rich["sha256"] = QString::fromLatin1(digest(data));
    QSaveFile file(extras.filePath(id));
    const auto json = QJsonDocument(rich).toJson(QJsonDocument::Compact);
    if (!file.open(QIODevice::WriteOnly) || file.write(json) != json.size() || !file.commit())
        throw "Could not save clipboard formatting";
}

static void restore(const QString &id, bool plain, const QDir &extras) {
    const auto data = history({"decode", id});
    if (data.isEmpty()) throw "Entry no longer available";
    const auto type = QMimeDatabase().mimeTypeForData(data).name();
    const bool image = type.startsWith("image/") && type != "image/svg+xml";
    if (plain && image) throw "This image has no plain text";
    auto *offer = new QMimeData;
    if (image) offer->setData(type, data);
    else offer->setText(QString::fromUtf8(data));
    QFile file(extras.filePath(id));
    if (!plain && file.open(QIODevice::ReadOnly)) {
        auto rich = QJsonDocument::fromJson(file.readAll()).object();
        if (rich.take("sha256").toString() == QString::fromLatin1(digest(data)))
            for (auto it = rich.begin(); it != rich.end(); ++it)
                offer->setData(it.key(), QByteArray::fromBase64(it.value().toString().toLatin1()));
    }
    QGuiApplication::clipboard()->setMimeData(offer);
    QGuiApplication::sync();
    if (!QGuiApplication::clipboard()->ownsClipboard()) throw "Could not set clipboard";
}

int main(int argc, char **argv) {
    qputenv("QT_WAYLAND_USE_DATA_CONTROL", "1");
    QGuiApplication app(argc, argv);
    auto *clipboard = app.clipboard();
    QDir extras(QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + "/cliphist/qs-formats");
    if (!extras.mkpath(".")) return 1;
    try { if (!extras.isEmpty(QDir::Files)) pruneFormats(extras); }
    catch (const char *error) { qWarning("%s", error); }
    QObject::connect(clipboard, &QClipboard::dataChanged, [&] {
        if (clipboard->ownsClipboard()) return;
        try { capture(clipboard->mimeData(), extras); }
        catch (const char *error) { qWarning("%s", error); }
    });
    QSocketNotifier commands(0, QSocketNotifier::Read);
    QObject::connect(&commands, &QSocketNotifier::activated, [&] {
        std::string line;
        if (!std::getline(std::cin, line)) return app.quit();
        const auto cmd = QString::fromStdString(line).split(' ');
        const auto id = QString::number(cmd.value(1).toULongLong());
        try {
            if (cmd.first() == "delete") {
                history({"delete"}, id.toLatin1());
                extras.remove(id);
            } else restore(id, cmd.first() == "plain", extras);
            std::cout << "ok" << std::endl;
        } catch (const char *error) { std::cout << error << std::endl; }
    });
    return app.exec();
}
