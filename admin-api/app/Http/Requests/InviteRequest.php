<?php

namespace App\Http\Requests;

use App\Enums\Role;
use App\Models\User;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class InviteRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()->can('invite', User::class);
    }

    protected function prepareForValidation(): void
    {
        $this->merge(['email' => mb_strtolower(trim((string) $this->input('email')))]);
    }

    public function rules(): array
    {
        return [
            'email' => ['required', 'string', 'email:rfc', 'max:254',
                Rule::unique('users', 'email')->where('status', 'active')],
            'role' => ['required', Rule::in(Role::invitable())], // لا يمكن دعوة مالك
        ];
    }

    public function messages(): array
    {
        return ['email.unique' => 'هذا البريد عضو بالفعل في الفريق.', 'role.in' => 'الدور غير مسموح به.'];
    }
}
