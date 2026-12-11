<?php

namespace App\Http\Controllers;

use App\Models\PracticeWord;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class PracticeWordController extends Controller
{
    public function index()
    {
        // Cache for 24 hours (86400 seconds)
        $words = Cache::remember('practice_words_list', 86400, function () {
            // Use DB::table instead of Eloquent to save memory when fetching all words
            return DB::table('practice_words')->pluck('word');
        });
        
        return response()->json($words);
    }

    public function getRandom()
    {
        $randomWord = PracticeWord::inRandomOrder()->first();
        return response()->json([
            'word' => $randomWord ? $randomWord->word : 'அகழ்வாரைத்'
        ]);
    }

    public function store(Request $request)
    {
        $validated = $request->validate([
            'word' => 'required|string|max:255|unique:practice_words,word',
        ]);

        $practiceWord = PracticeWord::create($validated);
        Cache::forget('practice_words_list');

        return response()->json($practiceWord, 201);
    }

    /** Super admin list: rows with ids, uncached. */
    public function manage()
    {
        return response()->json(PracticeWord::orderByDesc('id')->get(['id', 'word']));
    }

    public function update(Request $request, PracticeWord $practiceWord)
    {
        $validated = $request->validate([
            'word' => ['required', 'string', 'max:255', Rule::unique('practice_words', 'word')->ignore($practiceWord->id)],
        ]);

        $practiceWord->update($validated);
        Cache::forget('practice_words_list');

        return response()->json($practiceWord);
    }

    public function destroy(PracticeWord $practiceWord)
    {
        $practiceWord->delete();
        Cache::forget('practice_words_list');

        return response()->json(null, 204);
    }
}
