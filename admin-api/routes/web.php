<?php

use Illuminate\Support\Facades\Route;

Route::get('/', fn () => response()->json(['service' => 'jorah-admin-api', 'docs' => 'see admin-api/README.md']));
