<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\UpdateSettingsRequest;
use App\Models\Setting;
use App\Services\Audit;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class SettingsController extends Controller
{
    public function show(Request $request): JsonResponse
    {
        return response()->json(Setting::all_());
    }

    public function update(UpdateSettingsRequest $request): JsonResponse
    {
        $v = $request->validated();
        $v['maintenanceBanner'] = $v['maintenanceBanner'] ?? '';
        Setting::put($v);
        Audit::log($request->user(), 'settings.update', null, null, 'مهلة الجلسة: '.$v['sessionTimeoutMinutes'].' دقيقة');

        return response()->json(Setting::all_());
    }
}
