<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Factories\HasFactory;

class YappuSeerWord extends Model
{
    use HasFactory;

    /** The games only know these twelve seers. */
    public const SEERS = [
        'தேமா', 'புளிமா', 'கூவிளம்', 'கருவிளம்',
        'தேமாங்காய்', 'புளிமாங்காய்', 'கூவிளங்காய்', 'கருவிளங்காய்',
        'தேமாங்கனி', 'புளிமாங்கனி', 'கூவிளங்கனி', 'கருவிளங்கனி',
    ];

    protected $fillable = ['word', 'hint', 'seer_name'];
}
