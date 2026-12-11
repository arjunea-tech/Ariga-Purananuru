<?php

namespace App\Services;

use App\Models\LearningMode;
use App\Models\User;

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
    public function isFreeStyle(?User $user): bool
    {
        return preg_match('/free|open/i', $this->learningMode($user)) === 1;
    }
}
