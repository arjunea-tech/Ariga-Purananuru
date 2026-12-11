<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Activity extends Model
{
    /** Every game type the student apps can play, plus the custom canvas. */
    public const TYPES = [
        'custom', 'mcq', 'fill_blanks', 'flashcard', 'match', 'crossword', 'word_arrange',
        'speaking', 'role_play', 'sequencing', 'parts_of_speech', 'mind_map', 'writing',
        'odd_one_out', 'word_hunt', 'letter_basket', 'balloon_pop', 'word_builder',
        'eluthu_flashcard', 'eluthu_detective',
        'yappu_flashcard', 'yappu_seer', 'yappu_seer_p2n', 'yappu_seer_n2p', 'yappu_seer_build',
        'yappu_seer_speed', 'yappu_seer_match', 'yappu_seer_basket', 'yappu_asai_slice',
        'yappu_asai_detective', 'yappu_thalai', 'yappu_kural_puzzle', 'yappu_eetru_seer',
        'alahidu_fill_table', 'alahidu_spot_error', 'alahidu_fix_thalai', 'alahidu_true_false',
    ];

    protected $fillable = [
        'tenant_id',
        'chapter_id',
        'title',
        'type',
        'data_json',
        'created_by'
    ];

    protected $casts = [
        'data_json' => 'array',
    ];

    public function tenant()
    {
        return $this->belongsTo(Tenant::class);
    }

    public function chapter()
    {
        return $this->belongsTo(Chapter::class);
    }

    public function creator()
    {
        return $this->belongsTo(User::class, 'created_by');
    }
}
