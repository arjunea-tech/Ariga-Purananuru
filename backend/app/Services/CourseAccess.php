<?php

namespace App\Services;

use App\Models\Course;
use App\Models\User;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;

/**
 * Which courses a user may study. Students get the courses assigned to their
 * school plus the ones they bought; every other role can view all of them.
 */
class CourseAccess
{
    public function seesEverything(?User $user): bool
    {
        return $user !== null && $user->role !== 'student';
    }

    /** Ids of the active courses this student may study. */
    public function courseIds(User $user): array
    {
        $ids = DB::table('user_purchases')
            ->where('user_id', $user->id)
            ->where('status', 'successful')
            ->pluck('course_id');

        if ($user->tenant_id) {
            $ids = $ids->merge($this->schoolCourseIds($user->tenant_id));
        }

        return Course::where('is_active', true)->whereIn('id', $ids)->pluck('id')->all();
    }

    /** Ids of the courses assigned to a school, directly or through a package. */
    public function schoolCourseIds(int $tenantId): Collection
    {
        $direct = $this->activeAssignments($tenantId)
            ->whereNotNull('property_packages.course_id')
            ->pluck('property_packages.course_id');

        $viaPackage = $this->activeAssignments($tenantId)
            ->whereNull('property_packages.course_id')
            ->join('course_package_levels', 'property_packages.package_id', '=', 'course_package_levels.package_id')
            ->pluck('course_package_levels.course_id');

        return $direct->merge($viaPackage)->unique()->values();
    }

    /** A school's property_packages rows that are running today. */
    public function activeAssignments(int $tenantId)
    {
        $today = now()->toDateString();

        return DB::table('property_packages')
            ->join('properties', 'property_packages.property_id', '=', 'properties.id')
            ->where('properties.tenant_id', $tenantId)
            ->where('properties.is_active', true)
            ->where('property_packages.is_active', true)
            ->where(fn ($q) => $q->whereNull('property_packages.start_date')->orWhere('property_packages.start_date', '<=', $today))
            ->where(fn ($q) => $q->whereNull('property_packages.end_date')->orWhere('property_packages.end_date', '>=', $today));
    }

    public function levelIds(array $courseIds): array
    {
        return DB::table('course_package_levels')->whereIn('course_id', $courseIds)->distinct()->pluck('level_id')->all();
    }

    /** Distinct ids of the chapters taught in the given courses. */
    public function chapterIds(array $courseIds): array
    {
        return DB::table('level_chapter')->whereIn('level_id', $this->levelIds($courseIds))->distinct()->pluck('chapter_id')->all();
    }

    public function canViewCourse(?User $user, Course $course): bool
    {
        return $this->seesEverything($user)
            || ($user !== null && in_array($course->id, $this->courseIds($user)));
    }

    public function canViewLevel(User $user, $levelId): bool
    {
        return $this->seesEverything($user)
            || in_array((int) $levelId, $this->levelIds($this->courseIds($user)));
    }

    public function canViewChapter(User $user, $chapterId): bool
    {
        return $this->seesEverything($user)
            || in_array((int) $chapterId, $this->chapterIds($this->courseIds($user)));
    }

    /** The user's course that teaches this chapter, or null. */
    public function courseIdForChapter(User $user, $chapterId): ?int
    {
        return DB::table('course_package_levels')
            ->join('level_chapter', 'course_package_levels.level_id', '=', 'level_chapter.level_id')
            ->where('level_chapter.chapter_id', $chapterId)
            ->when(!$this->seesEverything($user), fn ($q) => $q->whereIn('course_package_levels.course_id', $this->courseIds($user)))
            ->value('course_package_levels.course_id');
    }
}
