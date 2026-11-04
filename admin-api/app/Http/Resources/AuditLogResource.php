<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class AuditLogResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => (string) $this->id,
            'at' => $this->created_at->toIso8601String(),
            'actorUid' => (string) $this->actor_id,
            'actorName' => $this->actor_name,
            'actorRole' => $this->actor_role,
            'action' => $this->action,
            'target' => $this->target_id,
            'details' => $this->details,
        ];
    }
}
