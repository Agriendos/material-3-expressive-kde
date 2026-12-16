// Union with one fix: menu rows tall enough for labels with line breaks, such as Tailscale's account row.
// Remove once Union's own sizeFromContents handles them.
#include <QProxyStyle>
#include <QStyleOptionMenuItem>
#include <QStylePlugin>

class MenuFix : public QProxyStyle {
public:
    MenuFix() : QProxyStyle(QStringLiteral("union")) {}
    QSize sizeFromContents(ContentsType type, const QStyleOption *option, const QSize &size, const QWidget *widget) const override {
        QSize s = QProxyStyle::sizeFromContents(type, option, size, widget);
        if (type == CT_MenuItem)
            if (auto item = qstyleoption_cast<const QStyleOptionMenuItem *>(option))
                s.rheight() += item->text.count(QLatin1Char('\n')) * QFontMetrics(item->font).lineSpacing();
        return s;
    }
};

class MenuFixPlugin : public QStylePlugin {
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QStyleFactoryInterface_iid FILE "menufix.json")
public:
    QStyle *create(const QString &) override { return new MenuFix; }
};
#include "menufix.moc"
