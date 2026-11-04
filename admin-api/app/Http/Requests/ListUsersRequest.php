<?php

namespace App\Http\Requests;

use App\Models\AppUser;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class ListUsersRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()->can('viewAny', AppUser::class);
    }

    public function rules(): array
    {
        return [
            'search' => ['nullable', 'string', 'max:100'],
            'status' => ['nullable', Rule::in(['all', 'active', 'disabled'])],
            'kind' => ['nullable', Rule::in(['all', 'patient', 'caregiver', 'both'])],
            'platform' => ['nullable', Rule::in(['all', 'ios', 'android'])],
            'page' => ['nullable', 'integer', 'min:1'],
            'perPage' => ['nullable', 'integer', 'min:1', 'max:200'],
        ];
    }
}
