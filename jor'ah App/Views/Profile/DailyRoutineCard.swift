import SwiftUI

/// بطاقة روتين اليوم في الملف الطبي: أوقات الاستيقاظ والوجبات والنوم التي يربط بها محرك الجدولة جرعات الدواء.
struct DailyRoutineCard: View {
    let routine: DailyRoutine
    let onChange: (DailyRoutine) -> Void

    var body: some View {
        FormCard(title: "روتين اليوم", symbolName: "sun.and.horizon.fill", tint: JorahColor.warning) {
            Text("تُقترح أوقات الجرعات الجديدة تلقائياً حول هذه الأوقات (قبل الإفطار، مع العشاء، قبل النوم).")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 6)

            routineRow(symbolName: "alarm", title: "الاستيقاظ", minutes: routine.wakeMinutes) { updated in
                var copy = routine; copy.wakeMinutes = updated; onChange(copy)
            }
            FormDivider()
            routineRow(symbolName: "cup.and.saucer.fill", title: "الإفطار", minutes: routine.breakfastMinutes) { updated in
                var copy = routine; copy.breakfastMinutes = updated; onChange(copy)
            }
            FormDivider()
            routineRow(symbolName: "fork.knife", title: "الغداء", minutes: routine.lunchMinutes) { updated in
                var copy = routine; copy.lunchMinutes = updated; onChange(copy)
            }
            FormDivider()
            routineRow(symbolName: "moon.haze.fill", title: "العشاء", minutes: routine.dinnerMinutes) { updated in
                var copy = routine; copy.dinnerMinutes = updated; onChange(copy)
            }
            FormDivider()
            routineRow(symbolName: "bed.double.fill", title: "النوم", minutes: routine.bedtimeMinutes) { updated in
                var copy = routine; copy.bedtimeMinutes = updated; onChange(copy)
            }
        }
    }

    private func routineRow(symbolName: String, title: LocalizedStringKey, minutes: Int, onSet: @escaping (Int) -> Void) -> some View {
        FormRow(symbolName: symbolName, title: title) {
            DatePicker(
                title,
                selection: Binding(
                    get: { routine.time(minutes) },
                    set: { onSet(DailyRoutine.minutes(of: $0)) }
                ),
                displayedComponents: .hourAndMinute
            )
            .labelsHidden()
        }
    }
}

#Preview {
    DailyRoutineCard(routine: .standard) { _ in }
        .padding()
        .background(JorahColor.background)
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
}
