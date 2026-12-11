<?php

namespace Tests\Feature;

use App\Models\User;
use App\Models\YappuSeerWord;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class GameContentAdminTest extends TestCase
{
    use RefreshDatabase;

    private function actingAsRole(string $role): void
    {
        Sanctum::actingAs(User::create([
            'name' => $role, 'username' => $role, 'password' => 'secret123', 'role' => $role,
        ]), guard: 'sanctum');
    }

    public function test_every_playable_type_can_be_created_and_unknown_ones_cannot(): void
    {
        $this->actingAsRole('super_admin');

        foreach (['flashcard', 'balloon_pop', 'yappu_seer_basket', 'alahidu_true_false'] as $type) {
            $this->postJson('/api/activities', ['title' => $type, 'type' => $type, 'data_json' => ['question' => 'q']])
                ->assertCreated();
        }
        $this->postJson('/api/activities', ['title' => 'x', 'type' => 'nope'])->assertUnprocessable();
    }

    public function test_seer_word_edits_reach_the_public_list_despite_the_cache(): void
    {
        $this->actingAsRole('super_admin');
        $this->getJson('/api/yappu-seer-words')->assertOk();

        $id = $this->postJson('/api/admin/yappu-seer-words', ['word' => 'காற்று', 'hint' => 'காற்-று', 'seer_name' => 'தேமா'])
            ->assertCreated()->json('id');
        $this->getJson('/api/yappu-seer-words')->assertJsonPath('தேமா.0.word', 'காற்று');

        $this->putJson("/api/admin/yappu-seer-words/$id", ['word' => 'பள்ளி', 'hint' => 'பள்-ளி', 'seer_name' => 'தேமா'])->assertOk();
        $this->getJson('/api/yappu-seer-words')->assertJsonPath('தேமா.0.word', 'பள்ளி');

        $this->deleteJson("/api/admin/yappu-seer-words/$id")->assertNoContent();
        $this->assertSame(0, YappuSeerWord::count());
    }

    public function test_practice_word_crud_and_duplicates(): void
    {
        $this->actingAsRole('super_admin');
        $id = $this->postJson('/api/admin/practice-words', ['word' => 'கல்'])->assertCreated()->json('id');
        $this->getJson('/api/practice-words')->assertExactJson(['கல்']);

        $this->postJson('/api/admin/practice-words', ['word' => 'கல்'])->assertUnprocessable();
        $this->putJson("/api/admin/practice-words/$id", ['word' => 'மண்'])->assertOk();
        $this->getJson('/api/practice-words')->assertExactJson(['மண்']);
        $this->deleteJson("/api/admin/practice-words/$id")->assertNoContent();
    }

    public function test_only_super_admin_can_change_the_shared_word_banks(): void
    {
        $this->actingAsRole('admin');
        $this->getJson('/api/admin/practice-words')->assertForbidden();
        $this->postJson('/api/admin/yappu-seer-words', [])->assertForbidden();
    }
}
