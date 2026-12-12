<?php

namespace App\Services;

use App\Models\LearningMode;
use App\Models\User;
use App\Models\UserCourseProgress;
use Illuminate\Support\Facades\DB;

class ProgressService
{
    public function __construct(private CourseAccess $access)
    {
    }

    /**
     * Code of the learning mode a student's school chose, for one course when
     * given. 'strict' (chapters unlock in order) when nothing was chosen.
     */
    public function learningMode(?User $user, ?int $courseId = null): string
    {
        if (!$user || $user->role !== 'student' || !$user->tenant_id) {
            return 'strict';
        }

        $assignments = $this->access->activeAssignments($user->tenant_id)
            ->whereNotNull('property_packages.learning_mode_ids')
            ->get(['property_packages.course_id', 'property_packages.learning_mode_ids']);

        // A row for this course wins over a package-wide row.
        if ($courseId) {
            $assignments = $assignments
                ->filter(fn ($row) => $row->course_id === null || (int) $row->course_id === $courseId)
                ->sortBy(fn ($row) => $row->course_id === null ? 1 : 0);
        }

        $modeIds = json_decode($assignments->first()->learning_mode_ids ?? '[]', true);

        return LearningMode::find($modeIds[0] ?? null)?->code ?? 'strict';
    }

    /** The apps treat any mode whose code contains "free" or "open" as free-style. */
    public function isFreeStyle(?User $user, int $courseId): bool
    {
        return preg_match('/free|open/i', $this->learningMode($user, $courseId)) === 1;
    }

    /**
     * Whether the student has reached this chapter: in at least one of their
     * courses it comes first in its level, follows a finished chapter, or the
     * course is free-style.
     */
    public function reachedChapter(User $user, int $chapterId): bool
    {
        if ($this->access->seesEverything($user)) {
            return true;
        }

        $places = DB::table('course_package_levels')
            ->join('level_chapter', 'course_package_levels.level_id', '=', 'level_chapter.level_id')
            ->whereIn('course_package_levels.course_id', $this->access->courseIds($user))
            ->where('level_chapter.chapter_id', $chapterId)
            ->distinct()
            ->get(['course_package_levels.course_id', 'level_chapter.level_id', 'level_chapter.sort_order']);

        foreach ($places as $place) {
            if ($this->isFreeStyle($user, $place->course_id)) {
                return true;
            }

            $level = fn () => DB::table('level_chapter')->where('level_id', $place->level_id);
            $previousOrder = $level()->where('sort_order', '<', $place->sort_order)->max('sort_order');
            if ($previousOrder === null) {
                return true;
            }

            $previous = $level()->where('sort_order', $previousOrder)->pluck('chapter_id');
            if (UserCourseProgress::where('user_id', $user->id)->whereIn('chapter_id', $previous)->where('status', 'completed')->exists()) {
                return true;
            }
        }

        return false;
    }
}
