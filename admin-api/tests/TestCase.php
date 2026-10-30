<?php

namespace Tests;

use Illuminate\Contracts\Auth\Authenticatable;
use Illuminate\Foundation\Testing\TestCase as BaseTestCase;

abstract class TestCase extends BaseTestCase
{
    protected function setUp(): void
    {
        parent::setUp();
        // محاكاة طلبات واجهة admin/ (نطاق stateful في Sanctum) لتفعيل الجلسة
        $this->withHeader('Origin', 'http://localhost:5173');
        $this->withHeader('Referer', 'http://localhost:5173/');
    }

    /** يبدّل المستخدم الحالي مع تنظيف جلسة المستخدم السابق (الجلسات قائمة على الكوكي). */
    public function actingAs(Authenticatable $user, $guard = null)
    {
        $this->flushSession();
        $this->app['auth']->forgetGuards();

        return parent::actingAs($user, $guard);
    }
}
