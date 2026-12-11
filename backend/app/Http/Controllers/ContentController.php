<?php

namespace App\Http\Controllers;

use App\Http\Controllers\Controller;
use App\Models\Content;
use App\Models\ContentAttachment;
use App\Services\CourseAccess;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Storage;

class ContentController extends Controller
{
    private const UPLOAD_TYPES = 'jpg,jpeg,png,gif,webp,mp4,mov,avi,mkv,webm,mp3,wav,ogg,m4a,pdf,doc,docx,xls,xlsx,ppt,pptx';

    public function __construct(private CourseAccess $access)
    {
    }

    /**
     * Display a listing of the resource.
     */
    public function index(Request $request)
    {
        $query = Content::with(['chapters', 'attachments'])->orderBy('sort_order');

        $user = $request->user();
        if (!$this->access->seesEverything($user)) {
            $chapterIds = $this->access->chapterIds($this->access->courseIds($user));
            $query->where('is_active', true)->whereHas('chapters', fn ($q) => $q->whereIn('chapters.id', $chapterIds));
        }

        return $query->get();
    }

    /**
     * Upload a single file and return its public URL.
     */
    public function upload(Request $request)
    {
        $request->validate([
            'file' => 'required|file|max:5120|extensions:' . self::UPLOAD_TYPES . '|mimes:' . self::UPLOAD_TYPES . ',qt,oga,ogv,mpga', // 5MB max (KB limits)
        ]);

        $file = $request->file('file');
        $originalName = $file->getClientOriginalName();
        $extension = strtolower($file->getClientOriginalExtension());
        
        // Determine subfolder by extension for Cloudinary organization
        $folder = match(true) {
            in_array($extension, ['jpg','jpeg','png','gif','webp']) => 'images',
            in_array($extension, ['mp4','mov','avi','mkv','webm'])        => 'videos',
            $extension === 'pdf'                                          => 'pdfs',
            in_array($extension, ['doc','docx'])                          => 'docs',
            in_array($extension, ['xls','xlsx'])                          => 'xlsx',
            in_array($extension, ['ppt','pptx'])                          => 'ppts',
            default                                                       => 'files',
        };

        // Determine resource type
        $resourceType = match($folder) {
            'images' => 'image',
            'videos' => 'video',
            default  => 'raw',
        };

        $options = [
            'folder' => "contents/{$folder}",
            'resource_type' => $resourceType
        ];
        
        if ($resourceType === 'raw') {
            // For raw files, explicitly append the extension to the public_id so Cloudinary URL contains it
            $options['public_id'] = uniqid() . '.' . $extension;
        }

        // Upload to Cloudinary (No local storage fallback allowed)
        try {
            $response = cloudinary()->uploadApi()->upload($file->getRealPath(), $options);
            $url = $response['secure_url'];
            $uniqueId = $url; // We store the full URL as unique_id
        } catch (\Exception $e) {
            Log::error("Cloudinary upload failed: " . $e->getMessage());
            return response()->json(['error' => 'Upload failed. Please try again.'], 500);
        }

        return response()->json([
            // The EditorJS image tool expects these two.
            'success'       => 1,
            'file'          => ['url' => $url],
            'url'           => $url,
            'unique_id'     => $uniqueId,
            'original_name' => $originalName,
            'extension'     => $extension,
            'size'          => $this->formatSizeUnits($file->getSize()),
            'type'          => $folder,
        ]);
    }

    private function formatSizeUnits($bytes)
    {
        if ($bytes >= 1048576) {
            $bytes = number_format($bytes / 1048576, 2) . ' MB';
        } elseif ($bytes >= 1024) {
            $bytes = number_format($bytes / 1024, 2) . ' KB';
        } elseif ($bytes > 1) {
            $bytes = $bytes . ' bytes';
        } elseif ($bytes == 1) {
            $bytes = $bytes . ' byte';
        } else {
            $bytes = '0 bytes';
        }

        return $bytes;
    }

    /**
     * Store a newly created resource in storage.
     */
    public function store(Request $request)
    {
        $validated = $request->validate([
            'name'           => 'required|string|max:255',
            'chapter_ids'    => 'nullable|array',
            'chapter_ids.*'  => 'exists:chapters,id',
            'sort_order'     => 'integer',
            'is_active'      => 'boolean',
            'text_content'   => 'nullable|string',
            'urls'           => 'nullable|array',
            'urls.*'         => 'nullable|string',
            'attachments'    => 'nullable|array',
            'attachments.*'  => 'nullable|array',
            'attachments.*.unique_id' => ['nullable', 'string', 'max:255', 'regex:' . ContentAttachment::UNIQUE_ID_PATTERN],
            'attachments.*.original_name' => 'nullable|string|max:255',
            'attachments.*.alias_name' => 'nullable|string|max:255',
        ]);

        $validated['external_url'] = !empty($validated['urls'])
            ? array_values(array_filter($validated['urls']))
            : null;
        unset($validated['urls']);

        $content = Content::create($validated);

        if ($request->has('chapter_ids')) {
            $content->chapters()->sync($request->chapter_ids ?? []);
        }

        if ($request->has('attachments')) {
            foreach ($request->attachments as $attachment) {
                if (!empty($attachment['unique_id'])) {
                    $content->attachments()->create([
                        'unique_id'     => $attachment['unique_id'],
                        'original_name' => $attachment['original_name'] ?? '',
                        'alias_name'    => $attachment['alias_name'] ?? $attachment['original_name'] ?? '',
                        'file_size'     => $attachment['size'] ?? '',
                        'file_extension'=> $attachment['extension'] ?? '',
                    ]);
                }
            }
        }

        return $content->load(['chapters', 'attachments']);
    }

    /**
     * Display the specified resource.
     */
    public function show(Request $request, Content $content)
    {
        $user = $request->user();
        if (!$this->access->seesEverything($user)) {
            $chapterIds = $this->access->chapterIds($this->access->courseIds($user));
            abort_unless(
                $content->is_active && $content->chapters()->whereIn('chapters.id', $chapterIds)->exists(),
                403,
                'You do not have access to this content.'
            );
        }

        return $content->load(['chapters', 'attachments']);
    }

    /**
     * Update the specified resource in storage.
     */
    public function update(Request $request, Content $content)
    {
        $validated = $request->validate([
            'name'           => 'required|string|max:255',
            'chapter_ids'    => 'nullable|array',
            'chapter_ids.*'  => 'exists:chapters,id',
            'sort_order'     => 'integer',
            'is_active'      => 'boolean',
            'text_content'   => 'nullable|string',
            'urls'           => 'nullable|array',
            'urls.*'         => 'nullable|string',
            'attachments'    => 'nullable|array',
            'attachments.*'  => 'nullable|array',
            'attachments.*.unique_id' => ['nullable', 'string', 'max:255', 'regex:' . ContentAttachment::UNIQUE_ID_PATTERN],
            'attachments.*.original_name' => 'nullable|string|max:255',
            'attachments.*.alias_name' => 'nullable|string|max:255',
        ]);

        $validated['external_url'] = !empty($validated['urls'])
            ? array_values(array_filter($validated['urls']))
            : null;
        unset($validated['urls']);

        $content->update($validated);

        if ($request->has('chapter_ids')) {
            $content->chapters()->sync($request->chapter_ids ?? []);
        }

        if ($request->has('attachments')) {
            // Get current unique IDs to avoid duplicates
            $currentUniqueIds = $content->attachments->pluck('unique_id')->toArray();
            $newUniqueIds = [];

            foreach ($request->attachments as $attachment) {
                if (!empty($attachment['unique_id'])) {
                    $newUniqueIds[] = $attachment['unique_id'];
                    if (!in_array($attachment['unique_id'], $currentUniqueIds)) {
                        $content->attachments()->create([
                            'unique_id'     => $attachment['unique_id'],
                            'original_name' => $attachment['original_name'] ?? '',
                            'alias_name'    => $attachment['alias_name'] ?? $attachment['original_name'] ?? '',
                            'file_size'     => $attachment['size'] ?? '',
                            'file_extension'=> $attachment['extension'] ?? '',
                        ]);
                    } else {
                        // Update alias_name if changed
                        $content->attachments()->where('unique_id', $attachment['unique_id'])->update([
                            'alias_name' => $attachment['alias_name'] ?? $attachment['original_name'] ?? ''
                        ]);
                    }
                }
            }

            // Mark missing as deleted
            $content->attachments()->whereNotIn('unique_id', $newUniqueIds)->update(['is_deleted' => true]);
        }

        return $content->load(['chapters', 'attachments']);
    }

    /**
     * Remove the specified resource from storage.
     */
    public function destroy(Content $content)
    {
        $content->delete();
        return response()->noContent();
    }

    /** Reached through the signed, expiring link in an attachment's download_url. */
    public function downloadAttachment(Request $request, $id)
    {
        $attachment = ContentAttachment::where('is_deleted', false)->findOrFail($id);
        // Never fetch anything but our own storage, whatever the row says.
        abort_unless(preg_match(ContentAttachment::UNIQUE_ID_PATTERN, $attachment->unique_id), 404);
        $url = $attachment->url; // Cloudinary URL

        $filename = ($attachment->alias_name ?: $attachment->original_name);
        
        // Ensure extension matches
        $ext = pathinfo($url, PATHINFO_EXTENSION);
        if (!$ext && str_contains($url, '.')) {
            $parts = explode('.', $url);
            $ext = end($parts);
        }
        
        if ($ext && !str_ends_with(strtolower($filename), '.' . strtolower($ext))) {
            $filename .= '.' . $ext;
        }

        $inline = $request->query('disposition') === 'inline' && strtolower($ext) === 'pdf';

        $stream = @fopen($url, 'r');
        abort_unless($stream, 502, 'The file could not be loaded.');

        return response()->streamDownload(function () use ($stream) {
            fpassthru($stream);
            fclose($stream);
        }, str_replace(['/', '\\'], '-', $filename), [
            'Content-Type' => $inline ? 'application/pdf' : 'application/octet-stream',
            'X-Content-Type-Options' => 'nosniff',
        ], $inline ? 'inline' : 'attachment');
    }
}
