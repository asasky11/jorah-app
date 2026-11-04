<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\AuditLogResource;
use App\Models\AuditLog;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

class ActivityController extends Controller
{
    public function __invoke(Request $request): AnonymousResourceCollection
    {
        $this->authorize('view-audit');
        $v = $request->validate(['limit' => ['nullable', 'integer', 'min:1', 'max:500']]);

        return AuditLogResource::collection(AuditLog::orderByDesc('created_at')->orderByDesc('id')->limit($v['limit'] ?? 200)->get());
    }
}
