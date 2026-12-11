<?php

namespace App\Console\Commands;

use App\Models\Activity;
use App\Models\Chapter;
use Illuminate\Console\Command;

class ExtractActivitiesFromContents extends Command
{
    protected $signature = 'activities:extract-from-contents';
    protected $description = 'Move embedded activity blocks from chapter contents into the activities table linked to each chapter';

    public function handle(): int
    {
        $moved = 0;
        $linked = 0;

        Chapter::with('contents')->chunk(50, function ($chapters) use (&$moved, &$linked) {
            foreach ($chapters as $chapter) {
                foreach ($chapter->contents as $content) {
                    $raw = $content->text_content;
                    if (!is_string($raw) || trim($raw) === '') {
                        continue;
                    }
                    $decoded = json_decode($raw, true);
                    if (!is_array($decoded) || !isset($decoded['blocks']) || !is_array($decoded['blocks'])) {
                        continue;
                    }

                    $remainingBlocks = [];
                    $changed = false;

                    foreach ($decoded['blocks'] as $block) {
                        if (($block['type'] ?? null) !== 'activity' || empty($block['data']) || !is_array($block['data'])) {
                            $remainingBlocks[] = $block;
                            continue;
                        }

                        $data = $block['data'];
                        $refId = $data['activityId'] ?? $data['activityReferenceId'] ?? null;

                        if ($refId && ($existing = Activity::find($refId))) {
                            if (!$existing->chapter_id) {
                                $existing->update(['chapter_id' => $chapter->id]);
                                $linked++;
                            }
                        } else {
                            $type = $data['type'] ?? 'custom';
                            if (!in_array($type, Activity::TYPES, true)) {
                                $type = 'custom';
                            }
                            $title = $data['title'] ?? $data['question'] ?? $type;
                            if (!is_string($title) || trim($title) === '') {
                                $title = $type;
                            }
                            $title = mb_substr(trim($title), 0, 250);

                            Activity::create([
                                'chapter_id' => $chapter->id,
                                'title' => $title,
                                'type' => $type,
                                'data_json' => $data,
                            ]);
                            $moved++;
                        }

                        $changed = true;
                    }

                    if ($changed) {
                        $decoded['blocks'] = array_values($remainingBlocks);
                        $content->update([
                            'text_content' => json_encode($decoded, JSON_UNESCAPED_UNICODE),
                        ]);
                    }
                }
            }
        });

        $this->info("Done! Moved {$moved} embedded activities to Activity Builder and linked {$linked} existing activities.");
        return self::SUCCESS;
    }
}
