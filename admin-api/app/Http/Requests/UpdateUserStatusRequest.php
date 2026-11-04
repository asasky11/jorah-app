<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class UpdateUserStatusRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()->can('moderate', $this->route('appUser'));
    }

    public function rules(): array
    {
        return ['status' => ['required', Rule::in(['active', 'disabled'])]];
    }
}
