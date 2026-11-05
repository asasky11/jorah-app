import Foundation
import Testing
@testable import jor_ah_App

/// اختبارات تخطيط تنبيهات الحر (`HeatAlertAgent.plan`): دالة نقية بلا شبكة ولا إشعارات.
@MainActor
struct HeatAlertAgentTests {
    /// لحظة ثابتة محاذية لبداية ساعة، فتكون حدود ساعات التوقعات متوقعة.
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let sensitiveDrug = "norvasc"
    private let plainDrug = "paracetamol"

    private func hour(_ offset: Int, celsius: Double) -> HeatAlertAgent.HourlyTemperature {
        .init(date: now.addingTimeInterval(TimeInterval(offset * 3600)), celsius: celsius)
    }

    private func dose(_ title: String, in minutes: Int, status: DoseStatus = .pending, type: ReminderType = .medication) -> ReminderItem {
        ReminderItem(title: title, detail: "قرص", time: now.addingTimeInterval(TimeInterval(minutes * 60)), type: type, status: status)
    }

    private func plan(_ items: [ReminderItem], _ forecast: [HeatAlertAgent.HourlyTemperature]) -> [HeatAlertAgent.PlannedAlert] {
        HeatAlertAgent.plan(items: items, forecast: forecast, now: now)
    }

    @Test func catalogAssumptionsHold() {
        #expect(DrugCatalog.entry(for: sensitiveDrug).map { HeatAlertAgent.isHeatSensitive($0.drugClass) } == true)
        #expect(DrugCatalog.entry(for: plainDrug).map { HeatAlertAgent.isHeatSensitive($0.drugClass) } == false)
    }

    @Test func schedulesAlertThirtyMinutesBeforeSensitiveDoseWhenHot() throws {
        let item = dose(sensitiveDrug, in: 180)
        let alerts = plan([item], [hour(2, celsius: 41), hour(3, celsius: 42)])
        let alert = try #require(alerts.first)
        #expect(alerts.count == 1)
        #expect(alert.id == "heat." + item.id.uuidString)
        #expect(alert.doseTime == item.time)
        #expect(alert.fireDate == item.time.addingTimeInterval(-30 * 60))
        #expect(alert.celsius == 42)
    }

    @Test func thresholdIsInclusive() {
        #expect(plan([dose(sensitiveDrug, in: 180)], [hour(3, celsius: 40)]).count == 1)
        #expect(plan([dose(sensitiveDrug, in: 180)], [hour(3, celsius: 39.9)]).isEmpty)
    }

    @Test func ignoresDrugsNotAffectedByHeat() {
        #expect(plan([dose(plainDrug, in: 180)], [hour(3, celsius: 45)]).isEmpty)
        #expect(plan([dose("دواء غير معروف في الكتالوج", in: 180)], [hour(3, celsius: 45)]).isEmpty)
    }

    @Test func ignoresDosesAlreadyTakenOrSkipped() {
        let hot = [hour(3, celsius: 45)]
        #expect(plan([dose(sensitiveDrug, in: 180, status: .taken)], hot).isEmpty)
        #expect(plan([dose(sensitiveDrug, in: 180, status: .skipped)], hot).isEmpty)
    }

    @Test func ignoresAppointments() {
        #expect(plan([dose(sensitiveDrug, in: 180, type: .appointment)], [hour(3, celsius: 45)]).isEmpty)
    }

    @Test func skipsDosesTooCloseOrBeyondHorizon() {
        let hot = (0..<48).map { hour($0, celsius: 45) }
        // أقرب من مهلة التنبيه: لا وقت لإرساله قبل الجرعة.
        #expect(plan([dose(sensitiveDrug, in: 20)], hot).isEmpty)
        #expect(plan([dose(sensitiveDrug, in: 30)], hot).isEmpty)
        #expect(plan([dose(sensitiveDrug, in: 31)], hot).count == 1)
        // خارج أفق ٢٤ ساعة.
        #expect(plan([dose(sensitiveDrug, in: 24 * 60 + 1)], hot).isEmpty)
        #expect(plan([dose(sensitiveDrug, in: 24 * 60)], hot).count == 1)
    }

    @Test func emptyForecastProducesNoAlerts() {
        #expect(plan([dose(sensitiveDrug, in: 180)], []).isEmpty)
    }

    @Test func hotHourBeforeTheWindowDoesNotTrigger() {
        // الجرعة بعد ٣ ساعات؛ الحرارة المرتفعة في الساعة الأولى فقط ولا تغطي نافذة النصف ساعة السابقة للجرعة.
        let forecast = [hour(1, celsius: 45), hour(2, celsius: 30), hour(3, celsius: 30)]
        #expect(plan([dose(sensitiveDrug, in: 180)], forecast).isEmpty)
    }

    @Test func usesPeakAcrossHoursOverlappingTheWindow() throws {
        // الجرعة بعد ٣ ساعات و١٠ دقائق: النافذة تبدأ ٢:٤٠ فتتداخل مع ساعتي ٢ و٣.
        let forecast = [hour(2, celsius: 41), hour(3, celsius: 38)]
        let alert = try #require(plan([dose(sensitiveDrug, in: 190)], forecast).first)
        #expect(alert.celsius == 41)
    }

    @Test func alertsAreSortedByFireDate() {
        let late = dose(sensitiveDrug, in: 600)
        let early = dose(sensitiveDrug, in: 120)
        let hot = (0..<24).map { hour($0, celsius: 44) }
        #expect(plan([late, early], hot).map(\.doseTime) == [early.time, late.time])
    }

    @Test func messageMentionsDegreesAndWater() {
        let alert = HeatAlertAgent.PlannedAlert(id: "heat.x", medicationName: "نورفاسك", doseTime: now, fireDate: now, celsius: 41.6)
        let text = HeatAlertAgent.message(for: alert, profile: nil)
        #expect(text.title.contains("نورفاسك"))
        #expect(text.body.contains("42"))
        #expect(text.body.contains("كوب ماء"))
    }

    @Test func messageDefersToDoctorForKidneyOrHeartPatients() {
        let alert = HeatAlertAgent.PlannedAlert(id: "heat.x", medicationName: "لازكس", doseTime: now, fireDate: now, celsius: 41)
        for condition in [ChronicCondition.kidney, .heart] {
            var profile = MedicalProfile(name: "مريض")
            profile.conditions = [condition]
            let text = HeatAlertAgent.message(for: alert, profile: profile)
            #expect(text.body.contains("طبيبك"))
            #expect(!text.body.contains("كوب ماء"))
        }
    }
}
