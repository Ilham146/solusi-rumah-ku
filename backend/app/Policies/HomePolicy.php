<?php

namespace App\Policies;

use App\Models\Home;
use App\Models\User;

class HomePolicy
{
    public function view(User $user, Home $home): bool
    {
        return $home->members()
            ->where('user_id', $user->id)
            ->exists();
    }

    public function update(User $user, Home $home): bool
    {
        return $this->isOwner($user, $home);
    }

    public function delete(User $user, Home $home): bool
    {
        return $this->isOwner($user, $home);
    }

    public function manageMembers(User $user, Home $home): bool
    {
        return $this->isOwner($user, $home);
    }

    private function isOwner(User $user, Home $home): bool
    {
        return $home->members()
            ->where('user_id', $user->id)
            ->where('role', 'owner')
            ->exists();
    }
}