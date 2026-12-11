<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * The AI tutor (Gemini RAG) feature was removed, so the embeddings table is no longer used.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::dropIfExists('content_chunks');
    }

    public function down(): void
    {
        Schema::create('content_chunks', function (Blueprint $table) {
            $table->id();
            $table->foreignId('content_id')->constrained()->onDelete('cascade');
            $table->integer('chunk_index');
            $table->text('chunk_text');
            $table->json('embedding');
            $table->timestamps();
        });
    }
};
