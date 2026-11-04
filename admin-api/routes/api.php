<?php

use App\Http\Controllers\Api\ActivityController;
use App\Http\Controllers\Api\AppUserController;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\SettingsController;
use App\Http\Controllers\Api\StatsController;
use App\Http\Controllers\Api\TeamController;
use App\Http\Controllers\Api\TwoFactorController;
use Illuminate\Support\Facades\Route;

Route::prefix('auth')->group(function () {
    Route::post('login', [AuthController::class, 'login'])->middleware('throttle:login');
    Route::post('firebase', [AuthController::class, 'firebase'])->middleware('throttle:login');
    Route::post('two-factor/challenge', [TwoFactorController::class, 'challenge'])->middleware('throttle:login');
    Route::middleware(['auth:sanctum'])->group(function () {
        Route::post('logout', [AuthController::class, 'logout']);
        Route::get('me', [AuthController::class, 'me']);
        Route::get('two-factor', [TwoFactorController::class, 'status']);
        Route::post('two-factor/setup', [TwoFactorController::class, 'setup']);
        Route::post('two-factor/confirm', [TwoFactorController::class, 'confirm'])->middleware('throttle:login');
        Route::delete('two-factor', [TwoFactorController::class, 'disable'])->middleware('throttle:login');
    });
});

Route::middleware(['auth:sanctum', 'active', 'throttle:api'])->group(function () {
    Route::get('stats', StatsController::class);

    Route::get('users', [AppUserController::class, 'index']);
    Route::get('users/{appUser:uid}', [AppUserController::class, 'show']);
    Route::get('users/{appUser:uid}/medical', [AppUserController::class, 'medical']);
    Route::patch('users/{appUser:uid}/status', [AppUserController::class, 'status']);
    Route::delete('users/{appUser:uid}', [AppUserController::class, 'destroy']); // حذف فردي فقط — لا حذف جماعي

    Route::get('team', [TeamController::class, 'index']);
    Route::post('team/invites', [TeamController::class, 'invite'])->middleware('throttle:invites');
    Route::delete('team/invites/{invite}', [TeamController::class, 'cancelInvite']);
    Route::patch('team/members/{member}/role', [TeamController::class, 'role']);
    Route::delete('team/members/{member}', [TeamController::class, 'revoke']);

    Route::get('activity', ActivityController::class);

    Route::get('settings', [SettingsController::class, 'show']);
    Route::put('settings', [SettingsController::class, 'update']);
});
