<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\InviteRequest;
use App\Http\Requests\UpdateRoleRequest;
use App\Http\Resources\MemberResource;
use App\Models\Invite;
use App\Models\User;
use App\Services\Audit;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class TeamController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $this->authorize('viewAny', User::class);
        $invites = Invite::with('inviter:id,name')->whereNull('accepted_at')->orderByDesc('created_at')->get()
            ->map(fn (Invite $i) => ['id' => (string) $i->id, 'email' => $i->email, 'role' => $i->role->value, 'invitedBy' => (string) $i->invited_by, 'invitedByName' => $i->inviter?->name ?? '', 'createdAt' => $i->created_at->toIso8601String(), 'expiresAt' => $i->expires_at->toIso8601String()]);

        return response()->json(['members' => MemberResource::collection(User::orderBy('created_at')->get()), 'invites' => $invites]);
    }

    public function invite(InviteRequest $request): JsonResponse
    {
        $v = $request->validated();
        $token = Str::random(48);
        $invite = Invite::updateOrCreate(['email' => $v['email']], [
            'role' => $v['role'], 'token_hash' => hash('sha256', $token), 'invited_by' => $request->user()->id,
            'expires_at' => now()->addDays(7), 'accepted_at' => null,
        ]);
        Audit::log($request->user(), 'team.invite', 'invite', $invite->email, $v['role']);

        // إرسال البريد غير مفعّل بعد؛ الدعوة تُقبل تلقائياً عند أول دخول Google بهذا البريد.
        return response()->json(['ok' => true, 'id' => (string) $invite->id], 201);
    }

    public function cancelInvite(Request $request, Invite $invite): JsonResponse
    {
        $this->authorize('invite', User::class);
        $invite->delete();
        Audit::log($request->user(), 'team.invite.cancel', 'invite', $invite->email);

        return response()->json(['ok' => true]);
    }

    public function role(UpdateRoleRequest $request, User $member): MemberResource
    {
        $role = $request->validated('role');
        $member->forceFill(['role' => $role])->save();
        Audit::log($request->user(), 'team.role', 'user', (string) $member->id, "{$member->name} → {$role}");

        return new MemberResource($member->refresh());
    }

    public function revoke(Request $request, User $member): JsonResponse
    {
        $this->authorize('revoke', $member);
        $member->forceFill(['status' => 'revoked'])->save();
        $member->tokens()->delete();
        DB::table('sessions')->where('user_id', $member->id)->delete();
        Audit::log($request->user(), 'team.revoke', 'user', (string) $member->id, $member->name);

        return response()->json(['ok' => true]);
    }
}
