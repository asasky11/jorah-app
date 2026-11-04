<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class AppUserResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'uid' => $this->uid,
            'displayName' => $this->display_name,
            // البريد يُعرض للموظفين والمالك فقط؛ المتعاون يرى قناعاً
            'email' => $request->user()?->isStaff() ? $this->email : $this->maskEmail($this->email),
            'kind' => $this->kind,
            'status' => $this->status,
            'platform' => $this->platform,
            'alzheimerMode' => $this->alzheimer_mode,
            'createdAt' => ($this->registered_at ?? $this->created_at)?->toIso8601String(),
            'lastActiveAt' => $this->last_active_at?->toIso8601String(),
            'medicationCount' => $this->medication_count,
            'caregiverCount' => $this->caregiver_count,
            'adherence' => $this->adherence,
        ];
    }

    private function maskEmail(?string $email): string
    {
        if (! $email || ! str_contains($email, '@')) {
            return '';
        }
        [$local, $domain] = explode('@', $email, 2);

        return mb_substr($local, 0, 1).'•••@'.$domain;
    }
}
