<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    private const TABLES = ['user_course_progress', 'user_assessment_attempts'];

    public function up(): void
    {
        // Activities outside a course have no course.
        Schema::table('user_course_progress', function (Blueprint $table) {
            $table->unsignedBigInteger('course_id')->nullable()->change();
        });

        Schema::table('user_assessment_attempts', function (Blueprint $table) {
            $table->unsignedInteger('total_questions')->default(0)->after('score');
            $table->unsignedInteger('correct_answers')->default(0)->after('total_questions');
        });

        // Deleting a user removes their progress too.
        foreach (self::TABLES as $name) {
            DB::table($name)->whereNotIn('user_id', DB::table('users')->select('id'))->delete();
            Schema::table($name, function (Blueprint $table) {
                $table->foreign('user_id')->references('id')->on('users')->cascadeOnDelete();
            });
        }
    }

    public function down(): void
    {
        foreach (self::TABLES as $name) {
            Schema::table($name, fn (Blueprint $table) => $table->dropForeign(['user_id']));
        }
        Schema::table('user_assessment_attempts', function (Blueprint $table) {
            $table->dropColumn(['total_questions', 'correct_answers']);
        });
    }
};
