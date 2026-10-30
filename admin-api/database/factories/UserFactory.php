<?php

namespace Database\Factories;

use App\Enums\Role;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<User> */
class UserFactory extends Factory
{
    public function definition(): array
    {
        return [
            'name' => fake()->name(),
            'email' => fake()->unique()->safeEmail(),
            'email_verified_at' => now(),
            'password' => 'password',
            'role' => Role::Collaborator,
            'status' => 'active',
        ];
    }

    public function owner(): static
    {
        return $this->state(['role' => Role::Owner]);
    }

    public function staff(): static
    {
        return $this->state(['role' => Role::Staff]);
    }

    public function collaborator(): static
    {
        return $this->state(['role' => Role::Collaborator]);
    }

    public function revoked(): static
    {
        return $this->state(['status' => 'revoked']);
    }
}
