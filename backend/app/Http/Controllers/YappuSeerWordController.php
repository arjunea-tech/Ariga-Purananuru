<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;
use App\Models\YappuSeerWord;

class YappuSeerWordController extends Controller
{
    public function index()
    {
        // Cache the grouped result for 24 hours (86400 seconds)
        // This prevents the expensive DB query and collection grouping from running on every request
        $grouped = Cache::remember('yappu_seer_words_grouped', 86400, function () {
            // Use DB::table instead of Eloquent models to save massive amount of memory
            $words = DB::table('yappu_seer_words')
                ->select('word', 'hint', 'seer_name')
                ->get();
            
            // Group by seer_name for easy frontend consumption
            return $words->groupBy('seer_name')->map(function ($items) {
                return $items->map(function ($item) {
                    return [
                        'word' => $item->word,
                        'hint' => $item->hint
                    ];
                });
            });
        });

        return response()->json($grouped);
    }

    /** Super admin list: rows with ids, uncached. */
    public function manage()
    {
        return response()->json(
            YappuSeerWord::orderByDesc('id')->get(['id', 'word', 'hint', 'seer_name'])
        );
    }

    public function store(Request $request)
    {
        $word = YappuSeerWord::create($this->validated($request));
        Cache::forget('yappu_seer_words_grouped');

        return response()->json($word, 201);
    }

    public function update(Request $request, YappuSeerWord $yappuSeerWord)
    {
        $yappuSeerWord->update($this->validated($request, $yappuSeerWord));
        Cache::forget('yappu_seer_words_grouped');

        return response()->json($yappuSeerWord);
    }

    public function destroy(YappuSeerWord $yappuSeerWord)
    {
        $yappuSeerWord->delete();
        Cache::forget('yappu_seer_words_grouped');

        return response()->json(null, 204);
    }

    private function validated(Request $request, ?YappuSeerWord $existing = null): array
    {
        return $request->validate([
            'word' => [
                'required', 'string', 'max:255',
                Rule::unique('yappu_seer_words', 'word')
                    ->where('seer_name', $request->input('seer_name'))
                    ->ignore($existing?->id),
            ],
            'hint' => 'required|string|max:255',
            'seer_name' => ['required', 'string', Rule::in(YappuSeerWord::SEERS)],
        ]);
    }
}
