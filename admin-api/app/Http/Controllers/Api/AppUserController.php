<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\ListUsersRequest;
use App\Http\Requests\UpdateUserStatusRequest;
use App\Http\Resources\AppUserResource;
use App\Models\AppUser;
use App\Services\Audit;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

class AppUserController extends Controller
{
    public function index(ListUsersRequest $request): AnonymousResourceCollection
    {
        $v = $request->validated();
        $q = AppUser::query()->orderByDesc('last_active_at');
        if ($s = trim($v['search'] ?? '')) {
            $q->where(function ($w) use ($s) {
                $w->where('display_name', 'like', '%'.addcslashes($s, '%_\\').'%')
                    ->orWhere('uid', 'like', addcslashes($s, '%_\\').'%')
                    ->orWhere('email_hash', hash('sha256', mb_strtolower($s)));
            });
        }
        foreach (['status', 'kind', 'platform'] as $f) {
            if (! empty($v[$f]) && $v[$f] !== 'all') {
                $q->where($f, $v[$f]);
            }
        }

        return AppUserResource::collection($q->paginate($v['perPage'] ?? 50));
    }

    public function show(Request $request, AppUser $appUser): AppUserResource
    {
        $this->authorize('view', $appUser);

        return new AppUserResource($appUser);
    }

    /** البيانات الطبية الحساسة — المالك فقط، ويُسجَّل كل اطلاع. */
    public function medical(Request $request, AppUser $appUser): JsonResponse
    {
        $this->authorize('viewMedical', $appUser);
        Audit::log($request->user(), 'user.view', 'app_user', $appUser->uid, $appUser->display_name);

        return response()->json(['medical' => $appUser->medical]);
    }

    public function status(UpdateUserStatusRequest $request, AppUser $appUser): AppUserResource
    {
        $status = $request->validated('status');
        $appUser->forceFill(['status' => $status])->save();
        Audit::log($request->user(), $status === 'disabled' ? 'user.disable' : 'user.enable', 'app_user', $appUser->uid, $appUser->display_name);

        return new AppUserResource($appUser->refresh());
    }

    /** حذف فردي بتأكيد؛ لا يوجد مسار حذف جماعي. */
    public function destroy(Request $request, AppUser $appUser): JsonResponse
    {
        $this->authorize('delete', $appUser);
        $request->validate(['confirm' => ['required', 'in:DELETE']]);
        $name = $appUser->display_name;
        $appUser->forceFill(['medical' => null, 'email' => null, 'status' => 'disabled'])->save(); // محو البيانات الحساسة
        $appUser->delete(); // soft delete
        Audit::log($request->user(), 'user.delete', 'app_user', $appUser->uid, $name);

        return response()->json(['ok' => true]);
    }
}
