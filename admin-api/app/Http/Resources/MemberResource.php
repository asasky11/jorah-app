<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class MemberResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'uid' => (string) $this->id,
            'email' => $this->email,
            'displayName' => $this->name,
            'role' => $this->role->value,
            'status' => $this->status,
            'twoFactorEnabled' => $this->hasTwoFactorEnabled(),
            'createdAt' => $this->created_at?->toIso8601String(),
            'lastSeenAt' => $this->last_seen_at?->toIso8601String(),
        ];
    }
}
