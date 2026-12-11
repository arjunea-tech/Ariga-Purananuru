<?php

namespace App\Http\Controllers;

use App\Models\Course;
use App\Services\CourseAccess;
use App\Services\ProgressService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class CourseController extends Controller
{
    public function __construct(private CourseAccess $access)
    {
    }

    public function index(Request $request)
    {
        $user = $request->user() ?? auth('sanctum')->user();
        $search = $request->query('search', '');
        $perPage = min(100, (int) $request->query('per_page', 0)); // 0 = return all (backwards-compat)

        // A super admin also sees deactivated courses, to be able to bring them back.
        $query = Course::query();
        if ($user?->role !== 'super_admin') {
            $query->where('is_active', true);
        }

        if ($user && $user->role === 'student') {
            $query->whereIn('id', $this->access->courseIds($user));
        }

        // Search by name or description
        if ($search !== '') {
            $query->where(function ($q) use ($search) {
                $q->where('name', 'like', "%{$search}%")
                  ->orWhere('description', 'like', "%{$search}%");
            });
        }

        // Filter by practice/activities if requested
        if ($request->boolean('only_practice')) {
            $query->where(function($q) {
                $q->whereHas('levels.assessments', function($sq) {
                    $sq->where('assessments.is_active', true);
                })
                ->orWhereHas('levels.chapters.assessments', function($sq) {
                    $sq->where('assessments.is_active', true);
                })
                ->orWhereHas('levels.chapters.contents', function($sq) {
                    $sq->where('contents.is_active', true)
                       ->where(function($ssq) {
                           $ssq->where('contents.text_content', 'like', '%"type":"activity"%')
                               ->orWhere('contents.text_content', 'like', '%"type": "activity"%')
                               ->orWhere('contents.text_content', 'like', '%activity-block%');
                       });
                });
            });
        }

        $query->latest();

        if ($perPage > 0) {
            $result = $query->paginate($perPage);

            return response()->json([
                'data'         => $result->items(),
                'total'        => $result->total(),
                'per_page'     => $result->perPage(),
                'current_page' => $result->currentPage(),
                'last_page'    => $result->lastPage(),
            ]);
        }

        return response()->json($query->get());
    }

    public function store(Request $request)
    {
        $validated = $request->validate([
            'name' => 'required|string|max:255',
            'description' => 'nullable|string',
            'is_active' => 'boolean',
            'price' => 'nullable|numeric|min:0',
            'original_price' => 'nullable|numeric|min:0',
            'cover_image' => 'nullable|string',
            'tags' => 'nullable|array',
        ]);

        $course = Course::create($validated);

        return response()->json($course, 201);
    }

    public function show(Course $course)
    {
        abort_unless($course->is_active || $this->access->seesEverything(auth('sanctum')->user()), 404);

        return response()->json($course);
    }

    public function update(Request $request, Course $course)
    {
        $validated = $request->validate([
            'name' => 'required|string|max:255',
            'description' => 'nullable|string',
            'is_active' => 'boolean',
            'price' => 'nullable|numeric|min:0',
            'original_price' => 'nullable|numeric|min:0',
            'cover_image' => 'nullable|string',
            'tags' => 'nullable|array',
        ]);

        $course->update($validated);

        return response()->json($course);
    }

    public function destroy(Course $course)
    {
        if (DB::table('user_purchases')->where('course_id', $course->id)->where('status', 'successful')->exists()) {
            return response()->json(['message' => 'Students have bought this course. Deactivate it instead of deleting it.'], 409);
        }

        $course->delete();
        return response()->noContent();
    }

    public function uploadCoverImage(Request $request)
    {
        $request->validate([
            'image' => 'required|image|mimes:jpeg,png,jpg,gif,webp|max:2048', // 2MB max
        ]);

        if ($request->hasFile('image')) {
            try {
                $file = $request->file('image');
                $response = cloudinary()->uploadApi()->upload($file->getRealPath(), [
                    'folder' => 'courses/covers',
                ]);
                return response()->json(['url' => $response['secure_url']]);
            } catch (\Exception $e) {
                \Illuminate\Support\Facades\Log::error('Cover upload failed: ' . $e->getMessage());

                return response()->json(['message' => 'Image upload failed. Please try again.'], 500);
            }
        }

        return response()->json(['message' => 'Image upload failed'], 400);
    }

    /**
     * A course's levels and chapters. Only someone who may study the course
     * gets the lesson contents; everyone else gets the outline for the store page.
     */
    public function getPlayerStructure(Request $request, Course $course, ProgressService $progress)
    {
        $user = $request->user() ?? auth('sanctum')->user();
        $hasAccess = $this->access->canViewCourse($user, $course);

        abort_unless($course->is_active || $hasAccess, 404);

        $relations = [
            'levels' => fn ($query) => $query->orderBy('levels.sort_order'),
            'levels.chapters' => fn ($query) => $query->orderBy('level_chapter.sort_order'),
            'levels.chapters.assessments' => fn ($query) => $query->where('assessments.is_active', true),
        ];
        if ($hasAccess) {
            $relations['levels.chapters.contents'] = fn ($query) => $query->where('contents.is_active', true)->orderBy('contents.sort_order');
            $relations['levels.chapters.contents.attachments'] = fn ($query) => $query->where('content_attachments.is_deleted', false);
        }
        $course->load($relations);

        // A level in several packages would otherwise be listed once per package.
        $course->setRelation('levels', $course->levels->unique('id')->values());

        $structure = $course->toArray();
        $structure['has_access'] = $hasAccess;
        $structure['learning_mode'] = $progress->learningMode($user, $course->id);

        if (!$hasAccess) {
            foreach ($structure['levels'] as &$level) {
                foreach ($level['chapters'] as &$chapter) {
                    $chapter['contents'] = [];
                }
                unset($chapter);
            }
            unset($level);
        }

        return response()->json($structure);
    }

    public function getStorefront(Request $request)
    {
        $user = auth('sanctum')->user();
        
        $purchasedCourseIds = [];
        if ($user) {
            $purchasedCourseIds = \Illuminate\Support\Facades\DB::table('user_purchases')
                ->where('user_id', $user->id)
                ->where('status', 'successful')
                ->pluck('course_id')
                ->toArray();
        }

        $courses = Course::where('is_active', true)
            ->whereNotIn('id', $purchasedCourseIds)
            ->get()
            ->map(function ($course) {
                // Add a default price of 500 for the store if it doesn't exist in DB
                $course->price = $course->price ?? 500;
                return $course;
            });

        return response()->json($courses);
    }
}
