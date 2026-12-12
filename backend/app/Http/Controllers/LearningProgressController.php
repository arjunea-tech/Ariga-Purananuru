<?php

namespace App\Http\Controllers;

use App\Models\Assessment;
use App\Models\Chapter;
use App\Models\Course;
use App\Models\Level;
use App\Models\User;
use App\Models\UserAssessmentAttempt;
use App\Models\UserCourseProgress;
use App\Services\CourseAccess;
use App\Services\ProgressService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class LearningProgressController extends Controller
{
    private const CHAPTER_XP = 100;

    public function __construct(private ProgressService $progress, private CourseAccess $access)
    {
    }

    /** The user whose progress is asked for: yourself, or a student of your school if you are staff. */
    private function targetUser(Request $request, $userId): User
    {
        $actor = $request->user();
        $target = User::findOrFail($userId);

        abort_unless(
            $actor->id === $target->id
            || $actor->role === 'super_admin'
            || (in_array($actor->role, ['admin', 'staff']) && $actor->tenant_id && (int) $actor->tenant_id === (int) $target->tenant_id),
            403
        );

        return $target;
    }

    /**
     * Get user progress for all levels in a course.
     */
    public function getUserProgress(Request $request, $userId, $courseId)
    {
        $user = $this->targetUser($request, $userId);
        $course = Course::with(['levels' => fn ($q) => $q->orderBy('sort_order')])->findOrFail($courseId);
        $hasAccess = $this->access->canViewCourse($user, $course);

        return response()->json([
            'levels' => $course->levels->unique('id')->values()->map(fn ($level) => [
                'level_id' => $level->id,
                'name' => $level->name,
                'is_unlocked' => $hasAccess,
            ]),
        ]);
    }

    /**
     * Get unlocked status for all chapters in a level.
     */
    public function getChapterProgress(Request $request, $userId, $levelId)
    {
        $user = $this->targetUser($request, $userId);
        $chapters = Level::findOrFail($levelId)->chapters()->orderBy('level_chapter.sort_order')->get();
        $chapterIds = $chapters->pluck('id');

        $mandatory = Assessment::whereIn('chapter_id', $chapterIds)
            ->where('is_mandatory', true)
            ->where('is_active', true)
            ->get(['id', 'chapter_id'])
            ->groupBy('chapter_id');
        $passed = UserAssessmentAttempt::where('user_id', $user->id)->where('passed', true)->pluck('assessment_id');
        $finished = UserCourseProgress::where('user_id', $user->id)
            ->whereIn('chapter_id', $chapterIds)
            ->where('status', 'completed')
            ->pluck('chapter_id');

        $hasAccess = $this->access->canViewLevel($user, $levelId);
        $freeStyle = DB::table('course_package_levels')
            ->where('level_id', $levelId)
            ->whereIn('course_id', $this->access->courseIds($user))
            ->pluck('course_id')
            ->contains(fn ($courseId) => $this->progress->isFreeStyle($user, $courseId));
        $previousCompleted = true;
        $data = [];

        foreach ($chapters as $chapter) {
            // A chapter with mandatory assessments is done when all of them are passed.
            $isCompleted = isset($mandatory[$chapter->id])
                ? $mandatory[$chapter->id]->pluck('id')->diff($passed)->isEmpty()
                : $finished->contains($chapter->id);

            $data[] = [
                'chapter_id' => $chapter->id,
                'name' => $chapter->name,
                'is_unlocked' => $hasAccess && ($freeStyle || $previousCompleted),
                'is_completed' => $isCompleted,
            ];
            $previousCompleted = $isCompleted;
        }

        return response()->json(['chapters' => $data]);
    }

    /**
     * Check if a specific level is accessible to a user.
     */
    public function getLevelAccess(Request $request, $userId, $levelId)
    {
        return response()->json([
            'is_unlocked' => $this->access->canViewLevel($this->targetUser($request, $userId), $levelId),
        ]);
    }

    /**
     * Mark a specific chapter as completed for the authenticated user.
     */
    public function completeChapter(Request $request, $chapterId)
    {
        $user = $request->user();
        $chapter = Chapter::findOrFail($chapterId);
        abort_unless($this->access->canViewChapter($user, $chapter->id), 403, 'You do not have access to this chapter.');

        abort_unless($this->progress->reachedChapter($user, $chapter->id), 403, 'Complete the previous chapter first.');

        $progress = UserCourseProgress::firstOrCreate(
            ['user_id' => $user->id, 'chapter_id' => $chapter->id, 'status' => 'completed'],
            [
                'course_id' => $this->access->courseIdForChapter($user, $chapter->id),
                'level_id' => DB::table('level_chapter')->where('chapter_id', $chapter->id)->value('level_id'),
                'completed_at' => now(),
            ]
        );

        $xpEarned = 0;
        $badges = [];

        if ($progress->wasRecentlyCreated) {
            $xpEarned = self::CHAPTER_XP;
            User::whereKey($user->id)->increment('total_xp', $xpEarned);

            $completed = UserCourseProgress::where('user_id', $user->id)
                ->where('status', 'completed')
                ->distinct()
                ->count('chapter_id');

            if ($completed === 1) {
                $badges[] = ['id' => 'first_step', 'title' => 'First Step', 'icon' => '🚀'];
            } elseif ($completed === 5) {
                $badges[] = ['id' => 'bookworm', 'title' => 'Bookworm', 'icon' => '📚'];
            }
        }

        return response()->json([
            'status' => 'success',
            'message' => 'Chapter marked as completed successfully',
            'rewards' => ['xp_earned' => $xpEarned, 'badges' => $badges],
        ]);
    }
}
