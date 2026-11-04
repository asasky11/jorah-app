<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class UpdateSettingsRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()->can('edit-settings');
    }

    public function rules(): array
    {
        return [
            'panelName' => ['required', 'string', 'max:60'],
            'sessionTimeoutMinutes' => ['required', 'integer', 'min:5', 'max:720'],
            'requireDeleteConfirmation' => ['required', 'boolean'],
            'auditRetentionDays' => ['required', 'integer', 'min:30', 'max:3650'],
            'maintenanceBanner' => ['present', 'nullable', 'string', 'max:300'],
        ];
    }
}
