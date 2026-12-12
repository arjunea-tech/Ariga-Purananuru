<?php

namespace App\Http\Controllers;

use App\Models\Chapter;
use App\Models\Course;
use App\Models\User;
use App\Services\CourseAccess;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;

class DashboardController extends Controller
{
    private const ACTIVITY_XP = 10;

    private const MODULE_COLORS = ['#22c55e', '#00B894', '#3b82f6', '#8b5cf6', '#ec4899', '#f59e0b', '#06b6d4'];

    public function __construct(private CourseAccess $access)
    {
    }

    /**
     * Fetch student dashboard analytics and gamified badges.
     */
    public function getStudentStats(Request $request)
    {
        $user = $request->user();

        $courses = Course::where('is_active', true)
            ->when($user->role === 'student', fn ($q) => $q->whereIn('id', $this->access->courseIds($user)))
            ->get();
        $courseIds = $courses->pluck('id')->all();
        $chaptersByCourse = $this->chaptersByCourse($courseIds);

        // Practice rows pile up with every game played and are not shown here.
        $progress = DB::table('user_course_progress')
            ->where('user_id', $user->id)
            ->whereIn('status', ['completed', 'activity_completed'])
            ->get();
        $completed = $progress->where('status', 'completed')->whereNotNull('chapter_id');
        $completedIds = $completed->pluck('chapter_id')->unique()->values();
        // Lesson questions only: practice rows do not count.
        $questions = $progress->where('status', 'activity_completed');
        $attempts = DB::table('user_assessment_attempts')->where('user_id', $user->id)->get();

        // 1. Overall completion
        $allChapters = $chaptersByCourse->flatten()->unique();
        $completedCount = $allChapters->intersect($completedIds)->count();
        $totalChapters = $allChapters->count();
        $completion = $this->percent($completedCount, $totalChapters);

        // 2. Questions answered, in lessons and in assessments
        $answered = $questions->count() + $attempts->sum('total_questions');
        $correct = $questions->where('score', '>=', 100)->count() + $attempts->sum('correct_answers');
        $accuracy = $this->percent($correct, $answered);

        // 3. Course by course
        $courseProgressions = $courses->map(function ($course) use ($chaptersByCourse, $completedIds, $questions) {
            $chapters = $chaptersByCourse->get($course->id, collect());
            $done = $chapters->intersect($completedIds)->count();
            $asked = $questions->whereIn('chapter_id', $chapters);
            $right = $asked->where('score', '>=', 100)->count();

            return [
                'course_id' => $course->id,
                'course_name' => $course->name,
                'total_chapters' => $chapters->count(),
                'completed_chapters' => $done,
                'percentage' => $this->percent($done, $chapters->count()),
                'questions_answered' => $asked->count(),
                'correct_answers' => $right,
                'wrong_answers' => $asked->count() - $right,
                'accuracy_percentage' => (int) round($this->percent($right, $asked->count())),
            ];
        })->values();

        $modules = $this->moduleProgressions($courseIds, $completedIds);

        return response()->json([
            'completion_percentage' => $completion,
            'completed_chapters' => $completedCount,
            'total_chapters' => $totalChapters,
            'total_attempts' => $attempts->count() + $questions->count() + $completed->count(),
            'passed_attempts' => $attempts->where('passed', true)->count(),
            'questions_answered' => $answered,
            'correct_answers' => $correct,
            'wrong_answers' => $answered - $correct,
            'average_score' => round((float) $attempts->avg('score'), 1),
            'accuracy_percentage' => $accuracy,
            'xp_points' => $user->total_xp ?? 0,
            'streak_days' => $this->currentStreak($user),
            'course_progressions' => $courseProgressions,
            'module_progressions' => $modules,
            'skill_mastery' => $modules->map(fn ($m) => [
                'course_id' => $m['course_id'],
                'topic' => $m['name'],
                'mastery' => $m['percentage'],
                'color' => $m['color'],
            ]),
            'weekly_activity' => $this->weeklyActivity($completed->concat($questions), $attempts),
            'monthly_study_hours' => $this->monthlyStudyHours($completed, $attempts),
            'certificates' => $this->certificates($user, $courseProgressions, $chaptersByCourse, $completed),
            'badges' => $this->badges($completedIds->count(), $attempts, $completion, $totalChapters),
            'completed_chapter_ids' => $completedIds,
        ]);
    }

    private function percent(float $part, float $whole): float
    {
        return $whole > 0 ? min(100, round($part / $whole * 100, 1)) : 0;
    }

    /** course id => ids of its distinct chapters */
    private function chaptersByCourse(array $courseIds): Collection
    {
        return DB::table('course_package_levels')
            ->join('level_chapter', 'course_package_levels.level_id', '=', 'level_chapter.level_id')
            ->whereIn('course_package_levels.course_id', $courseIds)
            ->distinct()
            ->get(['course_package_levels.course_id', 'level_chapter.chapter_id'])
            ->groupBy('course_id')
            ->map(fn ($rows) => $rows->pluck('chapter_id'));
    }

    private function moduleProgressions(array $courseIds, Collection $completedIds): Collection
    {
        $levels = DB::table('levels')
            ->join('course_package_levels', 'levels.id', '=', 'course_package_levels.level_id')
            ->where('levels.is_active', true)
            ->whereIn('course_package_levels.course_id', $courseIds)
            ->distinct()
            ->orderBy('levels.sort_order')
            ->orderBy('levels.id')
            ->get(['levels.id', 'levels.name', 'levels.code', 'levels.sort_order', 'course_package_levels.course_id']);

        $chapters = DB::table('level_chapter')->whereIn('level_id', $levels->pluck('id'))->get()->groupBy('level_id');

        // Modules unlock in order within each course.
        $previousDone = [];

        return $levels->map(function ($level, $index) use ($chapters, $completedIds, &$previousDone) {
            $ids = $chapters->get($level->id, collect())->pluck('chapter_id');
            $done = $ids->intersect($completedIds)->count();
            $percentage = (int) round($this->percent($done, $ids->count()));
            $unlocked = ($previousDone[$level->course_id] ?? true) || $done > 0;
            // An empty module does not hold back the next one.
            $previousDone[$level->course_id] = $ids->isEmpty() || $done === $ids->count();

            return [
                'id' => (string) $level->id,
                'course_id' => $level->course_id,
                'name' => $level->name,
                'code' => $level->code,
                'total_chapters' => $ids->count(),
                'completed_chapters' => $done,
                'percentage' => $percentage,
                'is_unlocked' => $unlocked,
                'color' => self::MODULE_COLORS[$index % count(self::MODULE_COLORS)],
            ];
        })->values();
    }

    /** Streaks are saved when the student studies, so a missed day shows up only here. */
    private function currentStreak(User $user): int
    {
        $last = $user->last_streak_date;

        return $last && Carbon::parse($last)->gte(now()->subDay()->startOfDay()) ? (int) $user->current_streak : 0;
    }

    /** Things finished on each day of this week, Monday first. */
    private function weeklyActivity(Collection $progress, Collection $attempts): array
    {
        $days = array_fill(0, 7, 0);
        $dates = $progress->pluck('completed_at')->concat($attempts->pluck('attempted_at'))->filter();

        foreach ($dates as $date) {
            $date = Carbon::parse($date);
            if ($date->gte(now()->startOfWeek(Carbon::MONDAY))) {
                $days[$date->dayOfWeekIso - 1]++;
            }
        }

        return $days;
    }

    /** Estimate for the last six months: half an hour a chapter, 0.3 an assessment. */
    private function monthlyStudyHours(Collection $completed, Collection $attempts): array
    {
        $perMonth = fn (Collection $dates) => $dates->filter()->countBy(fn ($date) => substr($date, 0, 7));
        $chapters = $perMonth($completed->pluck('completed_at'));
        $exams = $perMonth($attempts->pluck('attempted_at'));

        return collect(range(5, 0))->map(function ($monthsAgo) use ($chapters, $exams) {
            $month = now()->startOfMonth()->subMonths($monthsAgo);
            $key = $month->format('Y-m');

            return [
                'label' => $month->format('M'),
                'hours' => round($chapters->get($key, 0) * 0.5 + $exams->get($key, 0) * 0.3, 1),
            ];
        })->all();
    }

    private function certificates(User $user, Collection $courses, Collection $chaptersByCourse, Collection $completed): Collection
    {
        return $courses->where('percentage', '>=', 100)->map(function ($course) use ($user, $chaptersByCourse, $completed) {
            $date = Carbon::parse($completed->whereIn('chapter_id', $chaptersByCourse->get($course['course_id']))->max('completed_at'));

            return [
                'certificate_id' => sprintf('AW-%s-%04d-%05d', $date->format('Y'), $course['course_id'], $user->id),
                'course_name' => $course['course_name'],
                'completed_date' => $date->format('M d, Y'),
                'duration' => $course['total_chapters'] . ' lessons',
            ];
        })->values();
    }

    private function badges(int $chapters, Collection $attempts, float $completion, int $totalChapters): array
    {
        $badge = fn ($id, $title, $description, $icon, $xp, $unlocked) => compact('id', 'title', 'description', 'icon', 'xp', 'unlocked');

        return [
            $badge('first_step', 'First Step', 'Completed your first lesson topic', '🚀', 100, $chapters >= 1),
            $badge('bookworm', 'Bookworm', 'Read and finished 5+ lesson topics', '📚', 150, $chapters >= 5),
            $badge('scholar', 'Scholar', 'Scored a perfect 100% on any chapter test', '🎓', 300, $attempts->contains(fn ($a) => $a->score >= 100)),
            $badge('chapter_champ', 'Chapter Champion', 'Passed 3 or more assessments', '🏆', 200, $attempts->where('passed', true)->unique('assessment_id')->count() >= 3),
            $badge('graduation', 'Ultimate Graduation', 'Achieved 100% syllabus completion', '👑', 500, $completion >= 100 && $totalChapters > 0),
        ];
    }

    /**
     * Fetch student progress analytics for Staff/Admin tracking.
     */
    public function getStudentStatsForStaff(Request $request, $userId)
    {
        $currentUser = $request->user();
        $targetUser = User::findOrFail($userId);

        if ($currentUser->role !== 'super_admin'
            && (!$currentUser->tenant_id || (int) $targetUser->tenant_id !== (int) $currentUser->tenant_id)) {
            return response()->json(['error' => 'Unauthorized.'], 403);
        }

        $courses = Course::whereIn('id', $this->access->courseIds($targetUser))->get();
        $chaptersByCourse = $this->chaptersByCourse($courses->pluck('id')->all());
        $completedIds = DB::table('user_course_progress')
            ->where('user_id', $targetUser->id)
            ->where('status', 'completed')
            ->pluck('chapter_id');
        $attempts = DB::table('user_assessment_attempts')->where('user_id', $targetUser->id)->get();

        $allChapters = $chaptersByCourse->flatten()->unique();
        $completedCount = $allChapters->intersect($completedIds)->count();

        $coursesProgress = $courses->map(function ($course) use ($chaptersByCourse, $completedIds) {
            $chapters = $chaptersByCourse->get($course->id, collect());
            $done = $chapters->intersect($completedIds)->count();

            return [
                'course_name' => $course->name,
                'total_chapters' => $chapters->count(),
                'completed_chapters' => $done,
                'percentage' => $this->percent($done, $chapters->count()),
            ];
        })->where('total_chapters', '>', 0)->values();

        return response()->json([
            'completion_percentage' => $this->percent($completedCount, $allChapters->count()),
            'completed_chapters' => $completedCount,
            'total_chapters' => $allChapters->count(),
            'passed_attempts' => $attempts->where('passed', true)->count(),
            'average_score' => round((float) $attempts->avg('score'), 1),
            'total_courses' => $coursesProgress->count(),
            'courses_progress' => $coursesProgress,
        ]);
    }

    /**
     * Fetch global school/tenant statistics for Admins
     */
    public function getTenantStats(Request $request)
    {
        $currentUser = $request->user();

        $tenantId = $currentUser->tenant_id;
        if ($currentUser->role === 'super_admin') {
            $selected = $request->query('tenant_id');
            $tenantId = $selected && $selected !== 'all' ? (int) $selected : null;
        }

        $users = User::query();
        if ($currentUser->role !== 'super_admin' || $tenantId) {
            $users->where('tenant_id', $tenantId);
        }

        $courseIds = Course::where('is_active', true)
            ->when($tenantId, fn ($q) => $q->whereIn('id', $this->access->schoolCourseIds($tenantId)))
            ->pluck('id')
            ->all();
        $chapterIds = $this->access->chapterIds($courseIds);

        $studentIds = (clone $users)->where('role', 'student')->pluck('id');
        $completed = DB::table('user_course_progress')
            ->whereIn('user_id', $studentIds)
            ->whereIn('chapter_id', $chapterIds)
            ->where('status', 'completed')
            ->distinct()
            ->get(['user_id', 'chapter_id'])
            ->count();

        return response()->json([
            'total_students' => $studentIds->count(),
            'total_staff' => (clone $users)->where('role', 'staff')->count(),
            'active_courses' => count($courseIds),
            'overall_completion_rate' => $this->percent($completed, $studentIds->count() * count($chapterIds)),
        ]);
    }

    /**
     * Record a student's interactive activity (MCQ, Match, Flashcards, Assessment)
     * for XP tracking and streak counting.
     */
    public function recordActivity(Request $request)
    {
        $validated = $request->validate([
            'content_id'    => 'nullable|integer|exists:chapters,id', // the chapter the activity is in
            'course_id'     => 'nullable|integer|exists:courses,id',
            'activity_id'   => 'nullable|string|max:255',
            'activity_type' => 'required|string|in:mcq,match,flashcard,assessment,activity',
            'score'         => 'required|numeric|min:0|lte:total',
            'total'         => 'required|integer|min:1|max:100',
            // practice: unlimited tries that only keep the streak going
            'mode'          => 'nullable|string|in:lesson,practice',
        ]);

        $user = $request->user();
        $chapterId = $validated['content_id'] ?? null;
        $activityId = $validated['activity_id'] ?? null;
        $courseId = $validated['course_id'] ?? null;

        if ($chapterId) {
            abort_unless($this->access->canViewChapter($user, $chapterId), 403, 'You do not have access to this chapter.');
            $courseId = $this->access->courseIdForChapter($user, $chapterId);
        } elseif ($courseId && !$this->access->seesEverything($user) && !in_array($courseId, $this->access->courseIds($user))) {
            $courseId = null;
        }

        // One answer at a time per student: a double tap would otherwise pass
        // the checks below twice and pay twice.
        return DB::transaction(function () use ($user, $validated, $chapterId, $activityId, $courseId) {
            User::whereKey($user->id)->lockForUpdate()->first();
            $user->refresh();

            return $this->saveActivity($user, $validated, $chapterId, $activityId, $courseId);
        });
    }

    private function saveActivity(User $user, array $validated, ?int $chapterId, ?string $activityId, ?int $courseId)
    {
        $fraction = $validated['score'] / $validated['total'];
        $row = [
            'user_id'     => $user->id,
            'chapter_id'  => $chapterId,
            'activity_id' => $activityId,
            'course_id'   => $courseId,
            'score'       => round($fraction * 100),
            'completed_at' => now(),
            'updated_at'  => now(),
        ];
        $xpEarned = 0;

        // The games hub plays outside any chapter, so it counts as practice.
        if (!$chapterId || ($validated['mode'] ?? 'lesson') === 'practice') {
            DB::table('user_course_progress')->insert($row + ['status' => 'practice_completed', 'created_at' => now()]);
        } else {
            // One official row per question, keeping the best score. XP is paid
            // only for improving on it, so repeating a question earns nothing.
            $existing = DB::table('user_course_progress')
                ->where('user_id', $user->id)
                ->where('status', 'activity_completed')
                ->where('chapter_id', $chapterId)
                ->where('activity_id', $activityId)
                ->first();

            if ($existing) {
                $row['score'] = max($row['score'], $existing->score);
                DB::table('user_course_progress')->where('id', $existing->id)->update($row);
                $xpEarned = $this->activityXp($row['score']) - $this->activityXp($existing->score);
            } elseif ($this->recordedActivities($user, $chapterId) < $this->activitiesInChapter($chapterId)) {
                // The app makes up the activity ids, so a chapter never pays
                // for more activities than it really has.
                DB::table('user_course_progress')->insert($row + ['status' => 'activity_completed', 'created_at' => now()]);
                $xpEarned = $this->activityXp($row['score']);
            }
        }

        // Streak
        $today = now()->toDateString();
        $streakExtended = $user->last_streak_date !== $today;
        if ($streakExtended) {
            $continued = $user->last_streak_date === now()->subDay()->toDateString();
            $user->current_streak = $continued ? $user->current_streak + 1 : 1;
            $user->last_streak_date = $today;
            $xpEarned += $continued ? 25 : 0;
        }

        $user->total_xp += $xpEarned;
        $user->save();

        return response()->json([
            'success' => true,
            'xp_earned' => $xpEarned,
            'total_xp' => $user->total_xp,
            'current_streak' => $user->current_streak,
            'streak_extended' => $streakExtended,
            'activity_type' => $validated['activity_type'],
            'message' => "Activity recorded! You earned {$xpEarned} XP.",
        ]);
    }

    private function activityXp(float $score): int
    {
        return (int) round($score / 100 * self::ACTIVITY_XP);
    }

    private function recordedActivities(User $user, int $chapterId): int
    {
        return DB::table('user_course_progress')
            ->where('user_id', $user->id)
            ->where('chapter_id', $chapterId)
            ->where('status', 'activity_completed')
            ->count();
    }

    /** A chapter's activities and quizzes, saved on their own or inside its lesson. */
    private function activitiesInChapter(int $chapterId): int
    {
        $chapter = Chapter::findOrFail($chapterId);
        $blocks = $chapter->contents()->pluck('contents.text_content')
            ->flatMap(fn ($text) => json_decode((string) $text, true)['blocks'] ?? [])
            ->whereIn('type', ['activity', 'assessment'])
            ->count();

        return $blocks + $chapter->activities()->count() + $chapter->assessments()->where('is_active', true)->count();
    }

    /**
     * Reset student progress and assessment attempts back to 0.
     */
    public function resetStudentProgress(Request $request)
    {
        $user = $request->user();

        DB::transaction(function () use ($user) {
            DB::table('user_course_progress')->where('user_id', $user->id)->delete();
            DB::table('user_assessment_attempts')->where('user_id', $user->id)->delete();

            $user->total_xp = 0;
            $user->current_streak = 0;
            $user->last_streak_date = null;
            $user->save();
        });

        return response()->json([
            'success' => true,
            'message' => 'Progress reset successfully!'
        ]);
    }
}
