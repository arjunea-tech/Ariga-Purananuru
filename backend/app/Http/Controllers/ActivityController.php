<?php

namespace App\Http\Controllers;

use App\Services\CourseAccess;
use Illuminate\Http\Request;

use App\Models\Activity;
use Illuminate\Validation\Rule;

class ActivityController extends Controller
{
    public function __construct(private CourseAccess $access)
    {
    }

    public function index(Request $request)
    {
        $query = Activity::with('chapter:id,name');
        
        // Scope to tenant or global activities if applicable
        if ($request->user() && $request->user()->tenant_id) {
            $query->where(function ($q) use ($request) {
                $q->where('tenant_id', $request->user()->tenant_id)
                  ->orWhereNull('tenant_id');
            });
        }

        $user = $request->user();
        if (!$this->access->seesEverything($user)) {
            $chapterIds = $this->access->chapterIds($this->access->courseIds($user));
            $query->where(fn ($q) => $q->whereNull('chapter_id')->orWhereIn('chapter_id', $chapterIds));
        }

        if ($request->has('ids')) {
            $ids = is_array($request->ids) ? $request->ids : explode(',', $request->ids);
            $query->whereIn('id', $ids);
        }

        if ($request->has('type')) {
            $query->where('type', $request->type);
        }

        if ($request->has('chapter_id')) {
            $query->where('chapter_id', $request->chapter_id);
        }

        return response()->json($query->latest()->get());
    }

    public function store(Request $request)
    {
        $validated = $request->validate([
            'title' => 'required|string|max:255',
            'type' => ['required', 'string', Rule::in(Activity::TYPES)],
            'chapter_id' => 'nullable|integer|exists:chapters,id',
            'data_json' => 'nullable|array',
        ]);

        if ($request->user() && $request->user()->tenant_id) {
            $validated['tenant_id'] = $request->user()->tenant_id;
        }
        $validated['created_by'] = $request->user()?->id;

        $activity = Activity::create($validated);

        return response()->json($activity, 201);
    }

    public function show(Request $request, $id)
    {
        $activity = Activity::findOrFail($id);
        $user = $request->user();

        $otherSchool = $user->tenant_id && $activity->tenant_id && (int) $activity->tenant_id !== (int) $user->tenant_id;
        if ($otherSchool || ($activity->chapter_id && !$this->access->canViewChapter($user, $activity->chapter_id))) {
            return response()->json(['error' => 'Unauthorized'], 403);
        }

        return response()->json($activity);
    }

    public function update(Request $request, $id)
    {
        $activity = Activity::findOrFail($id);

        if ($request->user() && $request->user()->tenant_id && $activity->tenant_id !== $request->user()->tenant_id) {
            return response()->json(['error' => 'Unauthorized'], 403);
        }

        $validated = $request->validate([
            'title' => 'sometimes|required|string|max:255',
            'type' => ['sometimes', 'required', 'string', Rule::in(Activity::TYPES)],
            'chapter_id' => 'nullable|integer|exists:chapters,id',
            'data_json' => 'nullable|array',
        ]);

        $activity->update($validated);

        return response()->json($activity);
    }

    public function destroy(Request $request, $id)
    {
        $activity = Activity::findOrFail($id);

        if ($request->user() && $request->user()->tenant_id && $activity->tenant_id !== $request->user()->tenant_id) {
            return response()->json(['error' => 'Unauthorized'], 403);
        }

        $activity->delete();

        return response()->json(null, 204);
    }
}
