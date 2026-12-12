<?php

namespace App\Http\Controllers;

use App\Models\Assessment;
use App\Models\AssessmentQuestion;
use App\Models\QuestionOption;
use App\Models\User;
use App\Models\UserAssessmentAttempt;
use App\Models\UserCourseProgress;
use App\Services\CourseAccess;
use App\Services\ProgressService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class AssessmentController extends Controller
{
    public function __construct(private CourseAccess $access, private ProgressService $progress)
    {
    }

    public function index(Request $request)
    {
        $query = Assessment::with(['level', 'chapter', 'questions.options']);

        if ($request->has('level_id')) {
            $query->where('level_id', $request->level_id);
        }
        if ($request->has('chapter_id')) {
            $query->where('chapter_id', $request->chapter_id);
        }


        $user = $request->user();
        if (!$this->access->seesEverything($user)) {
            $courseIds = $this->access->courseIds($user);
            $query->where('is_active', true)->where(fn ($q) => $q
                ->whereIn('chapter_id', $this->access->chapterIds($courseIds))
                ->orWhereIn('level_id', $this->access->levelIds($courseIds)));

            return response()->json($query->latest()->get()->each->hideAnswers());
        }

        return response()->json($query->latest()->get());
    }

    public function store(Request $request)
    {
        $validated = $request->validate([
            'level_id' => 'nullable|exists:levels,id',
            'chapter_id' => 'nullable|exists:chapters,id',
            'title' => 'required|string|max:255',
            'description' => 'nullable|string',
            'pass_percentage' => 'nullable|numeric|min:0|max:100',
            'is_mandatory' => 'boolean',
            'duration_minutes' => 'nullable|integer|min:0',
            'allow_restart' => 'boolean',
            'review_mode' => 'nullable|string|in:instantly,after_completion',
            'activity_type' => 'nullable|string|in:listen_audio,read_passage,watch_video,plain',
            'prelude_content' => 'nullable|string',
            'is_active' => 'boolean',
            'questions' => 'nullable|array',
            'questions.*.question_text' => 'required|string',
            'questions.*.question_type' => 'nullable|string',
            'questions.*.additional_data' => 'nullable|array',
            'questions.*.media_url' => 'nullable|string',
            'questions.*.sort_order' => 'nullable|integer',
            'questions.*.options' => 'nullable|array',
            'questions.*.options.*.option_text' => 'required|string|max:500',
            'questions.*.options.*.is_correct' => 'required|boolean',
            'questions.*.options.*.sort_order' => 'nullable|integer',
        ]);

        $assessment = Assessment::create($request->only([
            'level_id',
            'chapter_id',
            'title',
            'description',
            'pass_percentage',
            'is_mandatory',
            'duration_minutes',
            'allow_restart',
            'review_mode',
            'activity_type',
            'prelude_content',
            'is_active'
        ]));

        if (isset($validated['questions'])) {
            foreach ($validated['questions'] as $qIndex => $questionData) {
                $question = $assessment->questions()->create([
                    'question_text' => $questionData['question_text'],
                    'question_type' => $questionData['question_type'] ?? 'multiple_choice',
                    'additional_data' => $questionData['additional_data'] ?? null,
                    'media_url' => $questionData['media_url'] ?? null,
                    'sort_order' => $questionData['sort_order'] ?? $qIndex,
                ]);

                if (isset($questionData['options'])) {
                    foreach ($questionData['options'] as $oIndex => $optionData) {
                        $question->options()->create([
                            'option_text' => $optionData['option_text'],
                            'is_correct' => $optionData['is_correct'],
                            'sort_order' => $optionData['sort_order'] ?? $oIndex,
                        ]);
                    }
                }
            }
        }

        return response()->json($assessment->load(['level', 'chapter', 'questions.options']), 201);
    }

    public function show(Request $request, Assessment $assessment)
    {
        $this->authorizeView($request->user(), $assessment);
        $assessment->load(['level', 'chapter', 'questions.options']);

        if (!$this->access->seesEverything($request->user())) {
            $assessment->hideAnswers();
        }

        return response()->json($assessment);
    }

    public function update(Request $request, Assessment $assessment)
    {
        $validated = $request->validate([
            'level_id' => 'nullable|exists:levels,id',
            'chapter_id' => 'nullable|exists:chapters,id',
            'title' => 'required|string|max:255',
            'description' => 'nullable|string',
            'pass_percentage' => 'nullable|numeric|min:0|max:100',
            'is_mandatory' => 'boolean',
            'duration_minutes' => 'nullable|integer|min:0',
            'allow_restart' => 'boolean',
            'review_mode' => 'nullable|string|in:instantly,after_completion',
            'activity_type' => 'nullable|string|in:listen_audio,read_passage,watch_video,plain',
            'prelude_content' => 'nullable|string',
            'is_active' => 'boolean',
            'questions' => 'nullable|array',
            'questions.*.question_text' => 'required|string',
            'questions.*.question_type' => 'nullable|string',
            'questions.*.additional_data' => 'nullable|array',
            'questions.*.media_url' => 'nullable|string',
            'questions.*.sort_order' => 'nullable|integer',
            'questions.*.options' => 'nullable|array',
            'questions.*.options.*.option_text' => 'required|string|max:500',
            'questions.*.options.*.is_correct' => 'required|boolean',
            'questions.*.options.*.sort_order' => 'nullable|integer',
        ]);

        $assessment->update($request->only([
            'level_id',
            'chapter_id',
            'title',
            'description',
            'pass_percentage',
            'is_mandatory',
            'duration_minutes',
            'allow_restart',
            'review_mode',
            'activity_type',
            'prelude_content',
            'is_active'
        ]));

        if (isset($validated['questions'])) {
            DB::transaction(function () use ($assessment, $validated) {
                $assessment->questions()->delete();
                foreach ($validated['questions'] as $qIndex => $questionData) {
                    $question = $assessment->questions()->create([
                        'question_text' => $questionData['question_text'],
                        'question_type' => $questionData['question_type'] ?? 'multiple_choice',
                        'additional_data' => $questionData['additional_data'] ?? null,
                        'media_url' => $questionData['media_url'] ?? null,
                        'sort_order' => $questionData['sort_order'] ?? $qIndex,
                    ]);

                    if (isset($questionData['options'])) {
                        foreach ($questionData['options'] as $oIndex => $optionData) {
                            $question->options()->create([
                                'option_text' => $optionData['option_text'],
                                'is_correct' => $optionData['is_correct'],
                                'sort_order' => $optionData['sort_order'] ?? $oIndex,
                            ]);
                        }
                    }
                }
            });
        }

        return response()->json($assessment->load(['level', 'chapter', 'questions.options']));
    }

    public function destroy(Assessment $assessment)
    {
        $assessment->delete();
        return response()->noContent();
    }

    private function authorizeView(User $user, Assessment $assessment): void
    {
        if ($this->access->seesEverything($user)) {
            return;
        }

        abort_unless($assessment->is_active && (
            ($assessment->chapter_id && $this->access->canViewChapter($user, $assessment->chapter_id))
            || ($assessment->level_id && $this->access->canViewLevel($user, $assessment->level_id))
        ), 403, 'You do not have access to this assessment.');
    }

    /** The apps ask this many questions, picked at random, when an assessment has more. */
    private const QUESTIONS_PER_ATTEMPT = 10;

    /**
     * Submit assessment attempt — calculates score and records pass/fail.
     */
    public function submitAttempt(Request $request, $assessmentId)
    {
        $assessment = Assessment::with('questions.options')->findOrFail($assessmentId);
        $user = $request->user();
        $this->authorizeView($user, $assessment);

        $validated = $request->validate([
            'answers' => 'present|array|max:500',
            'answers.*.question_id' => 'required|integer',
            'answers.*.selected_option_id' => 'required|integer', // 0 = not answered
        ]);

        // One answer per question: a repeated question counts once.
        $questions = $assessment->questions->keyBy('id');
        $answers = collect($validated['answers'])
            ->filter(fn ($answer) => $questions->has($answer['question_id']))
            ->keyBy('question_id');

        $correctAnswers = $answers->filter(function ($answer) use ($questions) {
            $option = $questions[$answer['question_id']]->options->firstWhere('id', $answer['selected_option_id']);

            return (bool) $option?->is_correct;
        })->count();

        // Skipping questions cannot raise the score.
        $totalQuestions = max($answers->count(), min(self::QUESTIONS_PER_ATTEMPT, $questions->count()));
        $score = $totalQuestions > 0 ? round(($correctAnswers / $totalQuestions) * 100, 2) : 0;
        $passed = $totalQuestions > 0 && $score >= $assessment->pass_percentage;

        $attempt = UserAssessmentAttempt::create([
            'user_id' => $user->id,
            'assessment_id' => $assessment->id,
            'score' => $score,
            'total_questions' => $totalQuestions,
            'correct_answers' => $correctAnswers,
            'passed' => $passed,
            'attempted_at' => now(),
        ]);

        // Passing a chapter's assessment completes the chapter, but never skips one.
        if ($passed && $assessment->chapter_id && $this->progress->reachedChapter($user, $assessment->chapter_id)) {
            UserCourseProgress::updateOrCreate(
                [
                    'user_id' => $user->id,
                    'chapter_id' => $assessment->chapter_id,
                    'status' => 'completed',
                ],
                [
                    'level_id' => $assessment->level_id,
                    'course_id' => $this->access->courseIdForChapter($user, $assessment->chapter_id),
                    'score' => $score,
                    'completed_at' => now(),
                ]
            );
        }

        return response()->json([
            'attempt_id' => $attempt->id,
            'score' => $score,
            'passed' => $passed,
            'total_questions' => $totalQuestions,
            'correct_answers' => $correctAnswers,
            'pass_percentage' => $assessment->pass_percentage,
        ]);
    }
}
