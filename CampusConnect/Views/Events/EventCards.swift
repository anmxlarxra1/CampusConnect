import SwiftUI

/// Colorful cover used by event cards and the detail header. Uses the uploaded
/// cover image when there is one, otherwise a category gradient + symbol.
struct EventCover: View {
    let event: CampusEvent
    var symbolSize: CGFloat = 54

    var body: some View {
        ZStack {
            LinearGradient.tinted(event.category.color)
            Image(systemName: event.category.icon)
                .font(.system(size: symbolSize, weight: .bold))
                .foregroundStyle(.white.opacity(0.22))
                .rotationEffect(.degrees(-12))
                .offset(x: symbolSize * 1.3, y: -symbolSize * 0.2)
            if let cover = event.coverImageUrl {
                RemoteImage(reference: cover) { Color.clear }
            }
        }
        .clipped()
    }
}

/// Large card for the Home "Happening soon" carousel.
struct EventHighlightCard: View {
    let event: CampusEvent

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            EventCover(event: event, symbolSize: 64)
            LinearGradient(colors: [.clear, .black.opacity(0.45)], startPoint: .center, endPoint: .bottom)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    TagLabel(text: event.isToday ? "Today" : event.startsAt.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)),
                             icon: "calendar", tint: .white.opacity(0.25), filled: true)
                    Spacer()
                    if event.isRegistered {
                        TagLabel(text: "Going", icon: "checkmark", tint: .ccSuccess, filled: true)
                    }
                }
                Spacer()
                Text(event.title)
                    .font(.ccHeadline)
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Label(event.location, systemImage: "mappin.and.ellipse")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.9))
                    .lineLimit(1)
            }
            .padding(Spacing.md)
        }
        .frame(width: 260, height: 150)
        .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        .shadow(color: event.category.color.opacity(0.3), radius: 12, y: 6)
    }
}

/// Row card for the Events list: date block + details.
struct EventRowCard: View {
    let event: CampusEvent

    var body: some View {
        HStack(spacing: Spacing.md) {
            VStack(spacing: 0) {
                Text(event.startsAt.monthShort)
                    .font(.caption2.weight(.bold))
                Text(event.startsAt.dayNumber)
                    .font(.system(.title2, design: .rounded, weight: .heavy))
            }
            .foregroundStyle(.white)
            .frame(width: 58, height: 64)
            .background(LinearGradient.tinted(event.category.color), in: RoundedRectangle(cornerRadius: Radius.md, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(event.category.title.uppercased())
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(event.category.color)
                    if event.isRegistered {
                        TagLabel(text: "Going", icon: "checkmark", tint: .ccSuccess)
                    } else if event.isFull {
                        TagLabel(text: "Full", tint: .ccDanger)
                    }
                }
                Text(event.title)
                    .font(.ccHeadline)
                    .foregroundStyle(Color.ccTextPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                HStack(spacing: Spacing.sm) {
                    Label(event.startsAt.timeShort, systemImage: "clock")
                    Label(event.location, systemImage: "mappin")
                        .lineLimit(1)
                }
                .font(.caption)
                .foregroundStyle(Color.ccTextSecondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.ccTextSecondary.opacity(0.6))
        }
        .ccCard(padding: Spacing.sm)
    }
}
