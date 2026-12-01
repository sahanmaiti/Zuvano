import Foundation

/// Resolves a schedule once per intent, independently of the model's entity order.
enum IntentNormalizer {
    nonisolated static func normalize(
        _ intents: [Intent],
        referenceDate: Date,
        calendar: Calendar = .current
    ) -> [Intent] {
        intents.map { intent in
            let temporal = intent.entities.filter { $0.kind == .dateTime }
            let timingSource = intent.timingSource ?? intent.sourcePhrase
            let contextualExpressions = temporal.map(\.rawExpression).filter {
                timingSource.range(of: $0, options: .caseInsensitive) == nil
            }
            let expressions = [timingSource] + contextualExpressions
            let schedule = ScheduleParser.resolve(
                expressions,
                kind: intent.kind,
                referenceDate: referenceDate,
                calendar: calendar
            )
            let ambiguous = intent.ambiguous || schedule?.ambiguous == true
                || intent.entities.contains(where: \.ambiguous)
            var entities = intent.entities.map { entity in
                IntentEntity(
                    id: entity.id,
                    kind: entity.kind,
                    rawExpression: entity.rawExpression,
                    normalizedValue: entity.kind == .dateTime
                        ? schedule?.startDate?.formatted(.iso8601)
                        : entity.rawExpression,
                    ambiguous: entity.ambiguous || (entity.kind == .dateTime && schedule?.ambiguous == true)
                )
            }
            if temporal.isEmpty, let schedule {
                entities.append(IntentEntity(
                    kind: .dateTime,
                    rawExpression: schedule.rawExpression,
                    normalizedValue: schedule.startDate?.formatted(.iso8601),
                    ambiguous: schedule.ambiguous
                ))
            }
            return Intent(
                id: intent.id,
                kind: intent.kind,
                sourcePhrase: intent.sourcePhrase,
                entities: entities,
                confidence: intent.confidence,
                ambiguous: ambiguous,
                attribution: intent.attribution,
                actionTitle: intent.actionTitle,
                timingSource: intent.timingSource,
                schedule: schedule
            )
        }
    }
}
