<?php

namespace Tests\Feature;

use App\Models\Activity;
use App\Models\Assessment;
use App\Models\Chapter;
use App\Models\Content;
use App\Models\Course;
use App\Models\LearningMode;
use App\Models\Level;
use App\Models\Package;
use App\Models\Property;
use App\Models\Tenant;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** What a student can open, and how their progress, scores and XP are counted. */
class StudentAccessTest extends TestCase
{
    use RefreshDatabase;

    private Tenant $school;
    private User $student;
    private Course $course;
    private Level $level;
    private Chapter $chapter;
    private Chapter $chapter2;
    private Content $content;
    private Package $package;

    protected function setUp(): void
    {
        parent::setUp();
        $this->school = Tenant::create(['tenant_name' => 'A', 'tenant_code' => 'A', 'email' => 'a@a.com', 'is_active' => true]);
        $this->student = $this->user('student', 'stu');
        $this->course = Course::create(['name' => 'C', 'is_active' => true, 'price' => 999]);
        $this->package = Package::create(['name' => 'P', 'code' => 'P', 'is_active' => true]);
        $this->level = Level::create(['name' => 'L', 'code' => 'L', 'is_active' => true]);
        $this->chapter = Chapter::create(['name' => 'One', 'code' => 'c1', 'is_active' => true]);
        $this->chapter2 = Chapter::create(['name' => 'Two', 'code' => 'c2', 'is_active' => true]);
        DB::table('course_package_levels')->insert(['course_id' => $this->course->id, 'package_id' => $this->package->id, 'level_id' => $this->level->id, 'is_mandatory' => 1, 'is_active' => 1]);
        $this->level->chapters()->sync([$this->chapter->id => ['sort_order' => 0], $this->chapter2->id => ['sort_order' => 1]]);
        $this->content = Content::create(['name' => 'ct', 'text_content' => 'PAIDSECRET', 'is_active' => true]);
        $this->content->chapters()->sync([$this->chapter->id]);
    }

    private function user(string $role, string $name, ?Tenant $tenant = null): User
    {
        return User::create(['name' => $name, 'username' => $name, 'password' => 'oldpass1', 'role' => $role,
            'tenant_id' => $role === 'super_admin' ? null : ($tenant ?? $this->school)->id]);
    }

    private function actAs(User $user): void
    {
        Sanctum::actingAs($user->fresh(), [], 'sanctum');
    }

    /** The school gets the course; optionally with a learning mode. */
    private function assignCourse(array $extra = []): void
    {
        $property = Property::firstOrCreate(['property_code' => 'PA'], ['tenant_id' => $this->school->id, 'property_name' => 'PA', 'max_users' => 10, 'is_active' => true]);
        DB::table('property_packages')->insert($extra + ['property_id' => $property->id, 'package_id' => $this->package->id, 'course_id' => $this->course->id, 'is_active' => 1]);
    }

    private function exam(int $questions): Assessment
    {
        $exam = Assessment::create(['level_id' => $this->level->id, 'chapter_id' => $this->chapter->id, 'title' => 't', 'pass_percentage' => 50, 'is_active' => true]);
        for ($i = 0; $i < $questions; $i++) {
            $q = $exam->questions()->create(['question_text' => "q$i", 'question_type' => 'multiple_choice', 'sort_order' => $i]);
            $q->options()->create(['option_text' => 'right', 'is_correct' => true, 'sort_order' => 0]);
            $q->options()->create(['option_text' => 'wrong', 'is_correct' => false, 'sort_order' => 1]);
        }

        return $exam->load('questions.options');
    }

    private function answer(Assessment $exam, int $question, bool $right = true): array
    {
        $q = $exam->questions[$question];

        return ['question_id' => $q->id, 'selected_option_id' => $q->options->firstWhere('is_correct', $right)->id];
    }

    public function test_lesson_contents_need_access_to_the_course(): void
    {
        $url = "/api/courses/{$this->course->id}/player-structure";
        $this->assertStringNotContainsString('PAIDSECRET', $this->getJson($url)->assertOk()->assertJson(['has_access' => false])->content());

        $exam = $this->exam(1);
        $this->actAs($this->student);
        $this->assertStringNotContainsString('PAIDSECRET', $this->getJson($url)->content());
        $this->assertSame([], $this->getJson('/api/chapters')->json());
        $this->assertSame([], $this->getJson('/api/contents')->json());
        $this->assertSame([], $this->getJson('/api/courses')->json());
        $this->getJson("/api/chapters/{$this->chapter->id}")->assertForbidden();
        $this->getJson("/api/contents/{$this->content->id}")->assertForbidden();
        $this->getJson("/api/assessments/{$exam->id}")->assertForbidden();
        $this->postJson("/api/assessments/{$exam->id}/submit", ['answers' => [$this->answer($exam, 0)]])->assertForbidden();
        $this->postJson("/api/chapters/{$this->chapter->id}/complete")->assertForbidden();
        $this->postJson('/api/student/record-activity', ['content_id' => $this->chapter->id, 'activity_type' => 'mcq', 'score' => 1, 'total' => 1])->assertForbidden();

        $this->assignCourse();
        $this->assertStringContainsString('PAIDSECRET', $this->getJson($url)->assertJson(['has_access' => true])->content());
        $this->getJson('/api/courses')->assertJsonCount(1);
        $this->getJson('/api/chapters')->assertJsonCount(2);
        $this->getJson("/api/contents/{$this->content->id}")->assertOk();
    }

    public function test_a_purchase_opens_the_course_and_an_ended_assignment_closes_it(): void
    {
        $this->actAs($this->student);
        $this->assignCourse(['end_date' => now()->subDay()->toDateString()]);
        $this->getJson('/api/courses')->assertJsonCount(0);

        DB::table('user_purchases')->insert(['user_id' => $this->student->id, 'course_id' => $this->course->id, 'status' => 'pending']);
        $this->getJson('/api/courses')->assertJsonCount(0);
        DB::table('user_purchases')->update(['status' => 'successful']);
        $this->getJson('/api/courses')->assertJsonCount(1);
        $this->getJson("/api/chapters/{$this->chapter->id}")->assertOk();

        $this->actAs($this->user('super_admin', 'super'));
        $this->deleteJson("/api/courses/{$this->course->id}")->assertStatus(409);
    }

    public function test_courses_can_be_searched(): void
    {
        $this->getJson('/api/courses?search=zzz')->assertOk()->assertJsonCount(0);
        $this->getJson('/api/courses?search=C')->assertOk()->assertJsonCount(1);
    }

    public function test_exam_answers_are_hidden_from_students(): void
    {
        $this->assignCourse();
        $exam = $this->exam(1);
        $urls = ["/api/assessments/{$exam->id}", '/api/assessments', "/api/levels/{$this->level->id}", '/api/chapters', "/api/courses/{$this->course->id}/player-structure"];

        $this->actAs($this->student);
        foreach ($urls as $url) {
            $this->assertStringNotContainsString('is_correct', $this->getJson($url)->assertOk()->content(), $url);
        }
        $this->actAs($this->user('super_admin', 'super'));
        $this->assertStringContainsString('is_correct', $this->getJson($urls[0])->content());
    }

    public function test_exam_scores_cannot_be_inflated_or_filed_under_another_student(): void
    {
        $this->assignCourse();
        $other = $this->user('student', 'other');
        $exam = $this->exam(2);
        $this->actAs($this->student);

        $this->postJson("/api/assessments/{$exam->id}/submit", ['user_id' => $other->id, 'answers' => array_fill(0, 5, $this->answer($exam, 0))])
            ->assertOk()->assertJson(['score' => 50, 'total_questions' => 2, 'correct_answers' => 1]);
        $this->assertDatabaseMissing('user_assessment_attempts', ['user_id' => $other->id]);
        $this->postJson("/api/assessments/{$exam->id}/submit", ['answers' => []])->assertOk()->assertJson(['score' => 0, 'passed' => false]);

        // Big exams ask ten random questions.
        $big = $this->exam(12);
        $ten = array_map(fn ($i) => $this->answer($big, $i), range(0, 9));
        $this->postJson("/api/assessments/{$big->id}/submit", ['answers' => $ten])->assertJson(['score' => 100, 'passed' => true]);
        $this->assertSame(1, DB::table('user_course_progress')->where('user_id', $this->student->id)->where('status', 'completed')->count());
    }

    public function test_chapters_unlock_in_order(): void
    {
        $url = "/api/users/{$this->student->id}/levels/{$this->level->id}/chapters/progress";
        $unlocked = fn () => array_column($this->getJson($url)->assertOk()->json('chapters'), 'is_unlocked');
        $this->actAs($this->student);
        $this->assertSame([false, false], $unlocked());

        $this->assignCourse();
        $this->assertSame([true, false], $unlocked());
        $this->postJson('/api/student/record-activity', ['content_id' => $this->chapter->id, 'activity_type' => 'mcq', 'score' => 1, 'total' => 1])->assertOk();
        $this->assertSame([true, false], $unlocked()); // one question is not the whole chapter
        $this->postJson("/api/chapters/{$this->chapter->id}/complete")->assertOk()->assertJsonPath('rewards.xp_earned', 100);
        $this->assertSame([true, true], $unlocked());
        $xp = $this->student->fresh()->total_xp;
        $this->postJson("/api/chapters/{$this->chapter->id}/complete")->assertOk()->assertJsonPath('rewards.xp_earned', 0);
        $this->assertSame($xp, $this->student->fresh()->total_xp);
    }

    public function test_free_style_unlocks_every_chapter(): void
    {
        $mode = LearningMode::create(['name' => 'Free', 'code' => 'FREE_STYLE', 'is_active' => true]);
        $this->assignCourse(['learning_mode_ids' => json_encode([$mode->id])]);
        $this->actAs($this->student);

        $chapters = $this->getJson("/api/users/{$this->student->id}/levels/{$this->level->id}/chapters/progress")->json('chapters');
        $this->assertSame([true, true], array_column($chapters, 'is_unlocked'));
        $this->getJson("/api/courses/{$this->course->id}/player-structure")->assertJson(['learning_mode' => 'FREE_STYLE']);
    }

    public function test_progress_of_others_is_private(): void
    {
        $other = $this->user('student', 'other');
        $schoolB = Tenant::create(['tenant_name' => 'B', 'tenant_code' => 'B', 'email' => 'b@b.com', 'is_active' => true]);
        $path = "levels/{$this->level->id}/chapters/progress";

        $this->actAs($this->student);
        $this->getJson("/api/users/{$other->id}/$path")->assertForbidden();
        $this->actAs($this->user('staff', 'staffb', $schoolB));
        $this->getJson("/api/users/{$other->id}/$path")->assertForbidden();
        $this->getJson("/api/users/{$other->id}/progress-stats")->assertForbidden();
        $this->actAs($this->user('staff', 'staffa'));
        $this->getJson("/api/users/{$other->id}/$path")->assertOk();
        $this->getJson("/api/users/{$other->id}/progress-stats")->assertOk();
    }

    /** Gives the first chapter this many activities. */
    private function addActivities(int $count): void
    {
        $block = ['type' => 'activity', 'data' => ['type' => 'mcq']];
        $this->content->update(['text_content' => json_encode(['blocks' => array_fill(0, $count, $block)])]);
    }

    public function test_xp_is_paid_once_and_never_for_made_up_scores(): void
    {
        $this->assignCourse();
        $this->addActivities(1);
        $this->actAs($this->student);
        $record = fn (array $extra) => $this->postJson('/api/student/record-activity', $extra + [
            'content_id' => $this->chapter->id, 'course_id' => $this->course->id, 'activity_id' => 'q1', 'activity_type' => 'mcq', 'score' => 1, 'total' => 2]);

        $record(['score' => 1000000, 'total' => 1000000])->assertStatus(422);
        $record(['score' => 3, 'total' => 2])->assertStatus(422);
        $record(['content_id' => 99999])->assertStatus(422);
        $record([])->assertOk()->assertJson(['xp_earned' => 5]);
        $record([])->assertOk()->assertJson(['xp_earned' => 0]);
        $record(['score' => 2])->assertOk()->assertJson(['xp_earned' => 5, 'total_xp' => 10]);
        $record(['score' => 0])->assertOk()->assertJson(['xp_earned' => 0]);
        // Ids the student made up, in one go or in two steps.
        $record(['activity_id' => 'fake', 'score' => 2])->assertOk()->assertJson(['xp_earned' => 0]);
        $record(['activity_id' => 'fake2', 'score' => 0])->assertOk();
        $record(['activity_id' => 'fake2', 'score' => 100, 'total' => 100])->assertOk()->assertJson(['xp_earned' => 0, 'total_xp' => 10]);
        // The games hub has no chapter: it keeps the streak going without XP.
        $record(['content_id' => null, 'mode' => 'lesson'])->assertOk()->assertJson(['xp_earned' => 0]);
        $record(['mode' => 'practice', 'score' => 2])->assertOk()->assertJson(['xp_earned' => 0]);
        $this->postJson('/api/student/record-activity', ['activity_type' => 'activity', 'score' => 1, 'total' => 1, 'mode' => 'practice'])->assertOk();
        $this->assertDatabaseHas('user_course_progress', ['status' => 'activity_completed', 'activity_id' => 'q1', 'score' => 100]);
    }

    public function test_activities_saved_on_the_chapter_pay_xp(): void
    {
        $this->assignCourse();
        foreach ([1, 2] as $i) {
            Activity::create(['chapter_id' => $this->chapter->id, 'title' => "Game $i", 'type' => 'mcq', 'data_json' => []]);
        }
        $this->actAs($this->student);
        $play = fn (string $id) => $this->postJson('/api/student/record-activity', [
            'content_id' => $this->chapter->id, 'activity_id' => $id, 'activity_type' => 'activity', 'mode' => 'lesson', 'score' => 1, 'total' => 1]);

        $play('act_1')->assertOk()->assertJson(['xp_earned' => 10]);
        $play('act_2')->assertOk()->assertJson(['xp_earned' => 10]);
        $play('act_3')->assertOk()->assertJson(['xp_earned' => 0, 'total_xp' => 20]);
    }

    public function test_chapters_are_completed_in_order(): void
    {
        $complete = fn (Chapter $chapter) => $this->postJson("/api/chapters/{$chapter->id}/complete");
        $this->assignCourse();
        $this->actAs($this->student);

        $complete($this->chapter2)->assertForbidden();
        $complete($this->chapter)->assertOk();
        $complete($this->chapter2)->assertOk();
        // Repeating is harmless, and staff may try any chapter.
        $complete($this->chapter2)->assertOk();
        $this->actAs($this->user('super_admin', 'super'));
        $complete($this->chapter2)->assertOk();
    }

    public function test_an_assessment_does_not_skip_a_chapter(): void
    {
        $this->assignCourse();
        $exam = $this->exam(1);
        $exam->update(['chapter_id' => $this->chapter2->id]);
        $this->actAs($this->student);
        $finished = fn () => DB::table('user_course_progress')->where('chapter_id', $this->chapter2->id)->where('status', 'completed')->exists();

        $this->postJson("/api/assessments/{$exam->id}/submit", ['answers' => [$this->answer($exam, 0)]])->assertJson(['passed' => true]);
        $this->assertFalse($finished());

        $this->postJson("/api/chapters/{$this->chapter->id}/complete")->assertOk();
        $this->postJson("/api/assessments/{$exam->id}/submit", ['answers' => [$this->answer($exam, 0)]])->assertJson(['passed' => true]);
        $this->assertTrue($finished());
    }

    public function test_students_do_not_see_draft_lessons(): void
    {
        $this->assignCourse();
        $draft = Content::create(['name' => 'draft', 'text_content' => 'DRAFT', 'is_active' => false]);
        $draft->chapters()->attach($this->chapter->id);

        $this->actAs($this->student);
        $this->getJson("/api/chapters/{$this->chapter->id}")->assertOk()->assertSee('PAIDSECRET')->assertDontSee('DRAFT');
        $this->actAs($this->user('super_admin', 'super'));
        $this->getJson("/api/chapters/{$this->chapter->id}")->assertOk()->assertSee('DRAFT');
    }

    public function test_another_courses_order_does_not_block_a_chapter(): void
    {
        $this->assignCourse();
        // An older level, in a course this school does not have, teaches it second.
        $elsewhere = Course::create(['name' => 'Other', 'is_active' => true]);
        DB::table('course_package_levels')->update(['course_id' => $elsewhere->id]);
        $mine = Level::create(['name' => 'M', 'code' => 'M', 'is_active' => true]);
        DB::table('course_package_levels')->insert(['course_id' => $this->course->id, 'package_id' => $this->package->id, 'level_id' => $mine->id, 'is_mandatory' => 1, 'is_active' => 1]);
        $mine->chapters()->sync([$this->chapter2->id => ['sort_order' => 0]]);

        $this->actAs($this->student);
        $this->postJson("/api/chapters/{$this->chapter2->id}/complete")->assertOk();
    }

    public function test_free_style_is_decided_per_course(): void
    {
        $strict = LearningMode::create(['name' => 'S', 'code' => 'STRICT', 'is_active' => true]);
        $free = LearningMode::create(['name' => 'F', 'code' => 'FREE_STYLE', 'is_active' => true]);
        $this->assignCourse(['learning_mode_ids' => json_encode([$strict->id])]);
        $freeCourse = Course::create(['name' => 'C2', 'is_active' => true]);
        $level = Level::create(['name' => 'L2', 'code' => 'L2', 'is_active' => true]);
        DB::table('course_package_levels')->insert(['course_id' => $freeCourse->id, 'package_id' => $this->package->id, 'level_id' => $level->id, 'is_mandatory' => 1, 'is_active' => 1]);
        $chapters = array_map(fn ($n) => Chapter::create(['name' => "f$n", 'code' => "f$n", 'is_active' => true])->id, [0, 1]);
        $level->chapters()->sync([$chapters[0] => ['sort_order' => 0], $chapters[1] => ['sort_order' => 1]]);
        $this->assignCourse(['course_id' => $freeCourse->id, 'learning_mode_ids' => json_encode([$free->id])]);

        $this->actAs($this->student);
        $this->postJson("/api/chapters/{$chapters[1]}/complete")->assertOk();
        $this->postJson("/api/chapters/{$this->chapter2->id}/complete")->assertForbidden();
    }

    public function test_the_dashboard_shows_only_real_numbers(): void
    {
        $this->actAs($this->student);
        $new = $this->getJson('/api/student/dashboard')->assertOk();
        $this->assertEquals(0, array_sum(array_column($new->json('monthly_study_hours'), 'hours')));
        $new->assertJson(['total_chapters' => 0, 'completion_percentage' => 0, 'questions_answered' => 0, 'streak_days' => 0]);

        $this->assignCourse();
        $this->addActivities(1);
        $exam = $this->exam(2);
        $this->postJson("/api/assessments/{$exam->id}/submit", ['answers' => [$this->answer($exam, 0), $this->answer($exam, 1, false)]])->assertJson(['passed' => true]);
        $this->postJson('/api/student/record-activity', ['content_id' => $this->chapter->id, 'activity_id' => 'q1', 'activity_type' => 'mcq', 'score' => 1, 'total' => 1])->assertOk();

        $this->getJson('/api/student/dashboard')->assertOk()->assertJson([
            'total_chapters' => 2, 'completed_chapters' => 1, 'completion_percentage' => 50,
            'questions_answered' => 3, 'correct_answers' => 2, 'wrong_answers' => 1, 'certificates' => [], 'streak_days' => 1,
        ])->assertJsonPath('module_progressions.0.completed_chapters', 1);

        $this->postJson("/api/chapters/{$this->chapter2->id}/complete")->assertOk();
        $this->getJson('/api/student/dashboard')->assertOk()
            ->assertJson(['completion_percentage' => 100])->assertJsonCount(1, 'certificates');

        DB::table('users')->where('id', $this->student->id)->update(['last_streak_date' => now()->subDays(5)->toDateString()]);
        $this->actAs($this->student);
        $this->getJson('/api/student/dashboard')->assertJson(['streak_days' => 0]);

        $this->actAs($this->user('admin', 'admina'));
        $this->getJson('/api/dashboard/tenant-stats')->assertOk()->assertJson(['total_students' => 1, 'active_courses' => 1, 'overall_completion_rate' => 100]);
        $this->getJson("/api/users/{$this->student->id}/progress-stats")->assertOk()->assertJson(['completion_percentage' => 100, 'completed_chapters' => 2]);
        // Deleting a student takes their progress along.
        $this->deleteJson("/api/users/{$this->student->id}")->assertOk();
        $this->assertDatabaseCount('user_course_progress', 0);
        $this->assertDatabaseCount('user_assessment_attempts', 0);
    }

    public function test_activities_follow_chapter_access(): void
    {
        $shared = Activity::create(['title' => 'g', 'type' => Activity::TYPES[0], 'data_json' => []]);
        $locked = Activity::create(['title' => 'l', 'type' => Activity::TYPES[0], 'data_json' => [], 'chapter_id' => $this->chapter->id]);
        $this->actAs($this->student);
        $this->getJson("/api/activities/{$shared->id}")->assertOk();
        $this->getJson("/api/activities/{$locked->id}")->assertForbidden();
        $this->assertStringNotContainsString('"title":"l"', $this->getJson('/api/activities')->assertOk()->content());
    }

    public function test_only_super_admins_edit_shared_lessons(): void
    {
        $property = Property::create(['tenant_id' => $this->school->id, 'property_code' => 'PB', 'property_name' => 'PB', 'max_users' => 10, 'is_active' => true]);
        $shared = Activity::create(['title' => 'g', 'type' => Activity::TYPES[0], 'data_json' => []]);
        $writes = [
            ['delete', "courses/{$this->course->id}"], ['post', 'courses'], ['post', 'levels'], ['post', 'chapters'], ['post', 'contents'],
            ['put', "contents/{$this->content->id}"], ['post', 'contents/upload'], ['post', 'assessments'], ['put', "activities/{$shared->id}"],
            ['post', "levels/{$this->level->id}/chapters"], ['post', "packages/{$this->package->id}/levels"], ['post', 'learning-modes'],
            ['put', "properties/{$property->id}"], ['delete', "properties/{$property->id}"],
        ];
        foreach (['staff', 'admin'] as $role) {
            $this->actAs($this->user($role, $role));
            foreach ($writes as [$method, $path]) {
                $this->json($method, "/api/$path")->assertForbidden();
            }
        }

        $this->actAs($this->user('super_admin', 'super'));
        $this->postJson("/api/levels/{$this->level->id}/chapters", [])->assertCreated();
        $this->putJson("/api/activities/{$shared->id}", ['type' => 'zzz'])->assertStatus(422);
        $this->putJson("/api/contents/{$this->content->id}", ['name' => 'x', 'attachments' => [['unique_id' => 'http://127.0.0.1/x', 'original_name' => 'n']]])->assertStatus(422);
    }

    public function test_schools_see_only_their_own_records(): void
    {
        $schoolB = Tenant::create(['tenant_name' => 'B', 'tenant_code' => 'B', 'email' => 'b@b.com', 'is_active' => true]);
        $other = Property::create(['tenant_id' => $schoolB->id, 'property_code' => 'PB', 'property_name' => 'PB', 'max_users' => 10, 'is_active' => true]);
        $this->actAs($this->user('admin', 'admina'));

        $this->assertSame([], $this->getJson('/api/properties')->json());
        $this->getJson("/api/properties/{$other->id}")->assertForbidden();
        $this->getJson("/api/tenants/{$schoolB->id}")->assertForbidden();
        $this->getJson("/api/tenants/{$this->school->id}")->assertOk();
    }

    public function test_attachment_links_are_signed_and_expire(): void
    {
        $attachment = $this->content->attachments()->create(['unique_id' => 'http://127.0.0.1/x', 'original_name' => 'n', 'alias_name' => 'n', 'file_size' => '', 'file_extension' => '']);

        $this->get("/api/attachments/{$attachment->id}/download")->assertForbidden();
        // Signed and untampered, but the file is not in our own storage.
        $link = $attachment->download_url;
        $this->get($link . '&disposition=inline')->assertNotFound();
        $this->travel(7)->hours();
        $this->get($link)->assertForbidden();
    }
}
