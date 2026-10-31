<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class TwoFactorCodeRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            // رمز TOTP من 6 أرقام أو رمز استرداد XXXXXX-XXXXXX
            'code' => ['required', 'string', 'max:20', 'regex:/^(\d{6}|[A-Za-z0-9]{6}-[A-Za-z0-9]{6})$/'],
        ];
    }

    public function messages(): array
    {
        return ['code.regex' => 'أدخل رمزاً من 6 أرقام أو رمز استرداد.'];
    }
}
