// SPDX-License-Identifier: GPL-3.0-or-later
// Hyaline window decoration: translucent titlebar, traffic lights, rounded client corners.

#include <KDecoration3/DecoratedWindow>
#include <KDecoration3/Decoration>
#include <KDecoration3/DecorationButton>
#include <KDecoration3/DecorationButtonGroup>
#include <KDecoration3/DecorationSettings>
#include <KDecoration3/DecorationShadow>
#include <KDecoration3/ScaleHelpers>
#include <KConfigGroup>
#include <KPluginFactory>
#include <KSharedConfig>

#include <QPainter>
#include <QPainterPath>

#include <cmath>

using namespace KDecoration3;

namespace
{
constexpr qreal TitleHeight = 36;
constexpr qreal ButtonSize = 13;
constexpr qreal ButtonGap = 8;
constexpr qreal SideMargin = 14;

// What "Customize Hyaline" can change. KWin has already reread the file when it asks for a reconfigure.
struct Look {
    qreal radius;
    qreal opacity; // the window tint of the Kvantum theme, so titlebar and window are one pane

    static Look read()
    {
        const KConfigGroup group = KSharedConfig::openConfig(QStringLiteral("kwinrc"))->group(QStringLiteral("org.hyaline.decoration"));
        return {std::clamp(group.readEntry("Radius", 18.0), 0.0, 24.0), std::clamp(group.readEntry("Opacity", 0.64), 0.2, 1.0)};
    }
};

QPainterPath topRounded(const QRectF &r, qreal radius)
{
    QPainterPath path(r.bottomLeft());
    path.lineTo(r.left(), r.top() + radius);
    path.arcTo(QRectF(r.left(), r.top(), radius * 2, radius * 2), 180, -90);
    path.lineTo(r.right() - radius, r.top());
    path.arcTo(QRectF(r.right() - radius * 2, r.top(), radius * 2, radius * 2), 90, -90);
    path.lineTo(r.bottomRight());
    path.closeSubpath();
    return path;
}

// One shadow image per focus state, shared by every window.
std::shared_ptr<DecorationShadow> sharedShadow(bool active, qreal radius)
{
    static std::weak_ptr<DecorationShadow> cache[2];
    static qreal cachedRadius[2];
    if (auto hit = cache[active].lock(); hit && cachedRadius[active] == radius) {
        return hit;
    }
    const int pad = active ? 56 : 36;
    const int drop = active ? 14 : 8;
    const qreal peak = active ? 0.46 : 0.28;
    const int core = qCeil(radius) * 2 + pad; // big enough that the corners never overlap
    const int size = core + pad * 2;
    // Distance outside a rounded rect whose top edge is moved down by dy.
    const auto distance = [&](qreal x, qreal y, qreal dy) {
        const qreal half = core / 2.0;
        const qreal qx = std::abs(x - size / 2.0) - half + radius;
        const qreal qy = std::abs(y - size / 2.0 - dy) - half + radius;
        return std::hypot(std::max(qx, 0.0), std::max(qy, 0.0)) + std::min(std::max(qx, qy), 0.0) - radius;
    };
    QImage image(size, size, QImage::Format_ARGB32_Premultiplied);
    for (int y = 0; y < size; ++y) {
        auto *line = reinterpret_cast<QRgb *>(image.scanLine(y));
        for (int x = 0; x < size; ++x) {
            // The window itself is translucent, so nothing may be painted beneath it.
            const qreal outside = std::clamp(distance(x + 0.5, y + 0.5, 0) + 0.5, 0.0, 1.0);
            const qreal falloff = std::clamp(1 - (distance(x + 0.5, y + 0.5, drop) + drop) / pad, 0.0, 1.0);
            line[x] = qRgba(0, 0, 0, qRound(255 * peak * std::pow(falloff, 2.6) * outside));
        }
    }
    auto shadow = std::make_shared<DecorationShadow>();
    shadow->setShadow(image);
    shadow->setPadding(QMarginsF(pad, pad, pad, pad));
    shadow->setInnerShadowRect(QRectF(size / 2, size / 2, 1, 1));
    cache[active] = shadow;
    cachedRadius[active] = radius;
    return shadow;
}
}

class HyalineDecoration : public Decoration
{
    Q_OBJECT
public:
    explicit HyalineDecoration(QObject *parent = nullptr, const QVariantList &args = {})
        : Decoration(parent, args)
    {
    }

    bool init() override;
    void paint(QPainter *painter, const QRectF &repaintArea) override;
    bool buttonsHovered() const;

private:
    void applyLook();
    void relayout();
    void refreshShadow();

    Look m_look{};
    DecorationButtonGroup *m_left = nullptr;
    DecorationButtonGroup *m_right = nullptr;
    std::shared_ptr<DecorationShadow> m_shadows[2]; // keeps both alive, so a focus change never redraws one
};

class HyalineButton : public DecorationButton
{
    Q_OBJECT
public:
    HyalineButton(DecorationButtonType type, HyalineDecoration *decoration, QObject *parent)
        : DecorationButton(type, decoration, parent)
        , m_decoration(decoration)
    {
        const auto *w = decoration->window();
        if (type == DecorationButtonType::Close) {
            connect(w, &DecoratedWindow::closeableChanged, this, &DecorationButton::setVisible);
            setVisible(w->isCloseable());
        } else if (type == DecorationButtonType::Minimize) {
            connect(w, &DecoratedWindow::minimizeableChanged, this, &DecorationButton::setVisible);
            setVisible(w->isMinimizeable());
        } else if (type == DecorationButtonType::Maximize) {
            connect(w, &DecoratedWindow::maximizeableChanged, this, &DecorationButton::setVisible);
            setVisible(w->isMaximizeable());
        }
        // The glyphs appear on all buttons together.
        connect(this, &DecorationButton::hoveredChanged, decoration, [decoration] {
            decoration->update(decoration->titleBar());
        });
    }

    static DecorationButton *create(DecorationButtonType type, Decoration *decoration, QObject *parent)
    {
        switch (type) {
        case DecorationButtonType::Close:
        case DecorationButtonType::Minimize:
        case DecorationButtonType::Maximize:
        case DecorationButtonType::KeepAbove:
        case DecorationButtonType::OnAllDesktops:
            return new HyalineButton(type, static_cast<HyalineDecoration *>(decoration), parent);
        default:
            return nullptr;
        }
    }

    void paint(QPainter *painter, const QRectF &) override
    {
        const auto *w = m_decoration->window();
        const bool lit = w->isActive() || m_decoration->buttonsHovered();
        QColor fill = lit ? colour() : w->color(ColorGroup::Inactive, ColorRole::Foreground);
        if (!lit) {
            fill.setAlphaF(0.28);
        } else if (isPressed()) {
            fill = fill.darker(135);
        }
        painter->save();
        painter->setRenderHint(QPainter::Antialiasing);
        const QRectF g = geometry();
        painter->translate(g.center());
        painter->setPen(Qt::NoPen);
        painter->setBrush(fill);
        const qreal r = ButtonSize / 2;
        painter->drawEllipse(QPointF(), r, r);
        if (lit && (m_decoration->buttonsHovered() || isChecked())) {
            painter->setBrush(Qt::NoBrush);
            painter->setPen(QPen(QColor(0, 0, 0, 165), 1.5, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
            drawGlyph(painter);
        }
        painter->restore();
    }

private:
    QColor colour() const
    {
        switch (type()) {
        case DecorationButtonType::Close:
            return QColor(255, 99, 92);
        case DecorationButtonType::Minimize:
            return QColor(255, 190, 71);
        case DecorationButtonType::Maximize:
            return QColor(61, 206, 109);
        default:
            return QColor(150, 160, 180);
        }
    }

    void drawGlyph(QPainter *p) const
    {
        constexpr qreal s = 2.7;
        switch (type()) {
        case DecorationButtonType::Close:
            p->drawLine(QPointF(-s, -s), QPointF(s, s));
            p->drawLine(QPointF(-s, s), QPointF(s, -s));
            break;
        case DecorationButtonType::Minimize:
            p->drawLine(QPointF(-3.2, 0), QPointF(3.2, 0));
            break;
        case DecorationButtonType::Maximize:
            if (isChecked()) {
                p->drawPolyline(QPolygonF{QPointF(-3, -.6), QPointF(-.6, -.6), QPointF(-.6, -3)});
                p->drawPolyline(QPolygonF{QPointF(3, .6), QPointF(.6, .6), QPointF(.6, 3)});
            } else {
                p->drawPolyline(QPolygonF{QPointF(-.8, -s), QPointF(-s, -s), QPointF(-s, .8)});
                p->drawPolyline(QPolygonF{QPointF(.8, s), QPointF(s, s), QPointF(s, -.8)});
            }
            break;
        case DecorationButtonType::KeepAbove:
            p->drawPolyline(QPolygonF{QPointF(-s, 1.2), QPointF(0, -1.6), QPointF(s, 1.2)});
            break;
        default:
            p->drawEllipse(QPointF(), 1.4, 1.4);
        }
    }

    HyalineDecoration *m_decoration;
};

bool HyalineDecoration::init()
{
    m_left = new DecorationButtonGroup(DecorationButtonGroup::Position::Left, this, &HyalineButton::create);
    m_right = new DecorationButtonGroup(DecorationButtonGroup::Position::Right, this, &HyalineButton::create);

    const auto *w = window();
    connect(w, &DecoratedWindow::sizeChanged, this, &HyalineDecoration::relayout);
    connect(w, &DecoratedWindow::maximizedChanged, this, &HyalineDecoration::relayout);
    connect(w, &DecoratedWindow::nextScaleChanged, this, &HyalineDecoration::relayout);
    connect(w, &DecoratedWindow::captionChanged, this, [this] {
        update(titleBar());
    });
    connect(w, &DecoratedWindow::paletteChanged, this, [this] {
        update();
    });
    connect(w, &DecoratedWindow::activeChanged, this, [this] {
        refreshShadow();
        update();
    });
    connect(settings().get(), &DecorationSettings::reconfigured, this, &HyalineDecoration::applyLook);
    connect(settings().get(), &DecorationSettings::decorationButtonsLeftChanged, this, &HyalineDecoration::relayout, Qt::QueuedConnection);
    connect(settings().get(), &DecorationSettings::decorationButtonsRightChanged, this, &HyalineDecoration::relayout, Qt::QueuedConnection);

    // Buttons come and go with these; the right group has to be moved back to the edge.
    // Queued, so the buttons have reacted first.
    connect(w, &DecoratedWindow::closeableChanged, this, &HyalineDecoration::relayout, Qt::QueuedConnection);
    connect(w, &DecoratedWindow::minimizeableChanged, this, &HyalineDecoration::relayout, Qt::QueuedConnection);
    connect(w, &DecoratedWindow::maximizeableChanged, this, &HyalineDecoration::relayout, Qt::QueuedConnection);

    setOpaque(false);
    applyLook();
    return true;
}

void HyalineDecoration::applyLook()
{
    m_look = Look::read();
    m_shadows[false] = sharedShadow(false, m_look.radius);
    m_shadows[true] = sharedShadow(true, m_look.radius);
    relayout();
    refreshShadow();
}

void HyalineDecoration::refreshShadow()
{
    setShadow(m_shadows[window()->isActive()]);
}

bool HyalineDecoration::buttonsHovered() const
{
    for (const auto *group : {m_left, m_right}) {
        const auto buttons = group->buttons();
        for (const auto *button : buttons) {
            if (button->isHovered()) {
                return true;
            }
        }
    }
    return false;
}

void HyalineDecoration::relayout()
{
    const auto *w = window();
    const bool maximized = w->isMaximized();
    const qreal scale = w->nextScale();
    const qreal radius = maximized ? 0 : snapToPixelGrid(m_look.radius, scale);
    const qreal title = snapToPixelGrid(TitleHeight, scale);

    setBorders(QMarginsF(0, title, 0, 0));
    setResizeOnlyBorders(maximized ? QMarginsF() : QMarginsF(8, 4, 8, 8));
    setTitleBar(QRectF(0, 0, w->width(), title));
    setBorderRadius(BorderRadius(radius));
    // A lit edge around a dark window, a thin shadow line around a light one.
    const QColor edge = w->color(ColorGroup::Active, ColorRole::TitleBar).lightnessF() < 0.5 ? QColor(255, 255, 255, 38) : QColor(0, 0, 0, 46);
    setBorderOutline(maximized ? BorderOutline() : BorderOutline(pixelSize(scale), edge, BorderRadius(radius)));
    setBlurRegion(QRegion(topRounded(titleBar(), radius).toFillPolygon().toPolygon()));

    for (auto *group : {m_left, m_right}) {
        const auto buttons = group->buttons();
        for (auto *button : buttons) {
            // Full-height hit area; only the dot is painted.
            button->setGeometry(QRectF(0, 0, ButtonSize + ButtonGap, title));
        }
        group->setSpacing(0);
    }
    m_left->setPos(QPointF(SideMargin - ButtonGap / 2, 0));
    m_right->setPos(QPointF(w->width() - m_right->geometry().width() - SideMargin + ButtonGap / 2, 0));
    update();
}

void HyalineDecoration::paint(QPainter *painter, const QRectF &repaintArea)
{
    const auto *w = window();
    const bool active = w->isActive();
    const auto group = active ? ColorGroup::Active : ColorGroup::Inactive;
    const QRectF bar = titleBar();

    painter->save();
    painter->setRenderHint(QPainter::Antialiasing);
    painter->setPen(Qt::NoPen);
    QColor tint = w->color(group, ColorRole::TitleBar);
    tint.setAlphaF(tint.lightnessF() < 0.5 ? m_look.opacity : std::min(0.96, m_look.opacity + 0.10)); // as look.sh does for the light Kvantum theme
    painter->setBrush(tint);
    painter->drawPath(topRounded(bar, w->isMaximized() ? 0 : borderRadius().topLeft()));

    // Centred on the window, but never under the buttons.
    const qreal gutter = std::max(m_left->geometry().right(), bar.width() - m_right->geometry().left()) + 10;
    const QRectF room = bar.adjusted(gutter, 0, -gutter, 0);
    if (room.width() > 20) {
        QFont font = settings()->font();
        font.setWeight(QFont::DemiBold);
        painter->setFont(font);
        painter->setPen(w->color(group, ColorRole::Foreground));
        painter->drawText(room, Qt::AlignCenter | Qt::TextSingleLine, QFontMetricsF(font).elidedText(w->caption(), Qt::ElideMiddle, room.width()));
    }
    painter->restore();

    m_left->paint(painter, repaintArea);
    m_right->paint(painter, repaintArea);
}

K_PLUGIN_FACTORY_WITH_JSON(HyalineDecorationFactory, "metadata.json", registerPlugin<HyalineDecoration>();)

#include "decoration.moc"
