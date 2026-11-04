<?php

namespace App\Services;

use Firebase\JWT\JWT;
use Firebase\JWT\Key;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Throwable;

/**
 * يتحقق من Firebase ID token وفق توثيق Firebase:
 * التوقيع RS256 بمفاتيح Google العامة، iss/aud = project id، exp/iat/auth_time.
 */
class FirebaseTokenVerifier
{
    private const CERTS_URL = 'https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com';

    public function __construct(private readonly ?string $projectId = null) {}

    public function verify(string $idToken): ?array
    {
        $projectId = $this->projectId ?? config('services.firebase.project_id');
        if (! $projectId) {
            return null;
        }

        try {
            $certs = Cache::remember('firebase.x509', 3600, fn () => Http::timeout(5)->get(self::CERTS_URL)->throw()->json());
            if (! is_array($certs) || $certs === []) {
                return null;
            }
            JWT::$leeway = 30;
            $keys = array_map(fn ($pem) => new Key($pem, 'RS256'), $certs);
            $claims = (array) JWT::decode($idToken, $keys);
        } catch (Throwable) {
            return null;
        }

        if (($claims['aud'] ?? null) !== $projectId) {
            return null;
        }
        if (($claims['iss'] ?? null) !== "https://securetoken.google.com/{$projectId}") {
            return null;
        }
        if (empty($claims['sub']) || ! is_string($claims['sub']) || strlen($claims['sub']) > 128) {
            return null;
        }
        if (($claims['auth_time'] ?? PHP_INT_MAX) > time() + 30) {
            return null;
        }

        return $claims;
    }
}
