<?php

namespace Database\Factories;

use App\Models\AppUser;
use Illuminate\Database\Eloquent\Factories\Factory;
use Illuminate\Support\Str;

/** @extends Factory<AppUser> */
class AppUserFactory extends Factory
{
    private const MEDS = ['ميتفورمين', 'أملوديبين', 'أتورفاستاتين', 'ليفوثيروكسين', 'أوميبرازول', 'أسبرين', 'دونيبيزيل', 'ميمانتين', 'لوسارتان', 'فيتامين د'];

    private const DOSES = ['500 ملغ', '5 ملغ', '20 ملغ', '50 مكغ', '40 ملغ', '81 ملغ', '10 ملغ', '1000 وحدة'];

    private const SCHED = ['مرة يومياً — صباحاً', 'مرتين يومياً', 'مرة يومياً — مساءً', 'كل 8 ساعات'];

    private const COND = ['سكري النوع الثاني', 'ارتفاع ضغط الدم', 'قصور الغدة الدرقية', 'الزهايمر المبكر', 'ارتفاع الكوليسترول'];

    public function definition(): array
    {
        $n = fake()->unique()->numberBetween(1, 999);
        $kind = fake()->randomElement(['patient', 'patient', 'patient', 'caregiver', 'caregiver', 'both']);
        $medCount = $kind === 'caregiver' ? 0 : fake()->numberBetween(1, 6);
        $registered = fake()->dateTimeBetween('-180 days', '-1 day');
        $meds = [];
        for ($i = 0; $i < $medCount; $i++) {
            $meds[] = ['name' => fake()->randomElement(self::MEDS), 'dose' => fake()->randomElement(self::DOSES), 'schedule' => fake()->randomElement(self::SCHED), 'stock' => fake()->numberBetween(0, 60)];
        }

        return [
            'uid' => 'u_'.Str::lower(Str::random(20)),
            'display_name' => sprintf('مستخدم #%03d', $n),       // بيانات مجهولة
            'email' => sprintf('user%03d@example.test', $n),
            'kind' => $kind,
            'status' => fake()->boolean(6) ? 'disabled' : 'active',
            'platform' => fake()->boolean(65) ? 'ios' : 'android',
            'alzheimer_mode' => $kind !== 'caregiver' && fake()->boolean(22),
            'medication_count' => $medCount,
            'caregiver_count' => $kind === 'caregiver' ? 0 : fake()->numberBetween(0, 2),
            'adherence' => fake()->numberBetween(55, 100),
            'medical' => [
                'medications' => $meds,
                'conditions' => fake()->randomElements(self::COND, fake()->numberBetween(0, 2)),
                'nextAppointment' => fake()->boolean(60) ? ['clinic' => 'مركز الرعاية الأولية', 'date' => fake()->dateTimeBetween('now', '+20 days')->format(DATE_ATOM)] : null,
                'lastDoses' => [],
            ],
            'registered_at' => $registered,
            'last_active_at' => fake()->dateTimeBetween($registered, 'now'),
        ];
    }
}
