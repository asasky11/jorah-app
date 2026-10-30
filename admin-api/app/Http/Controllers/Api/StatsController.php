<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\AppUser;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class StatsController extends Controller
{
    public function __invoke(Request $request): JsonResponse
    {
        $this->authorize('viewAny', AppUser::class);
        $q = AppUser::query();
        $since7 = now()->subDays(7);
        $days = ['الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'];
        $weekly = [];
        for ($i = 6; $i >= 0; $i--) {
            $d = now()->subDays($i)->startOfDay();
            $weekly[] = ['day' => $days[$d->dayOfWeek], 'count' => (clone $q)->whereBetween('last_active_at', [$d, $d->copy()->endOfDay()])->count()];
        }

        return response()->json([
            'totalUsers' => (clone $q)->count(),
            'activeUsers' => (clone $q)->where('status', 'active')->where('last_active_at', '>=', $since7)->count(),
            'caregivers' => (clone $q)->whereIn('kind', ['caregiver', 'both'])->count(),
            'medications' => (int) (clone $q)->sum('medication_count'),
            'newThisWeek' => (clone $q)->where('registered_at', '>=', $since7)->count(),
            'disabledUsers' => (clone $q)->where('status', 'disabled')->count(),
            'weeklyActive' => $weekly,
            'platforms' => [
                'ios' => (clone $q)->where('platform', 'ios')->count(),
                'android' => (clone $q)->where('platform', 'android')->count(),
            ],
        ]);
    }
}
