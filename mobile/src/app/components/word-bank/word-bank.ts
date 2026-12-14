import { Component, OnInit, computed, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { NotificationService } from '../../services/notification.service';
import { BankWord, WordBankService, WordKind } from '../../services/word-bank';

@Component({
  selector: 'app-word-bank',
  standalone: true,
  imports: [FormsModule],
  templateUrl: './word-bank.html',
})
export class WordBank implements OnInit {
  private service = inject(WordBankService);
  private notify = inject(NotificationService);

  readonly seers = [
    'தேமா', 'புளிமா', 'கூவிளம்', 'கருவிளம்',
    'தேமாங்காய்', 'புளிமாங்காய்', 'கூவிளங்காய்', 'கருவிளங்காய்',
    'தேமாங்கனி', 'புளிமாங்கனி', 'கூவிளங்கனி', 'கருவிளங்கனி',
  ];

  kind = signal<WordKind>('yappu-seer-words');
  words = signal<BankWord[]>([]);
  search = signal('');
  seerFilter = signal('');
  editingId = signal<number | null>(null);
  saving = signal(false);

  form = { word: '', hint: '', seer_name: this.seers[0] };

  filtered = computed(() => {
    const q = this.search().trim();
    const seer = this.seerFilter();
    return this.words().filter(w => (!q || w.word.includes(q)) && (!seer || w.seer_name === seer));
  });

  ngOnInit(): void {
    this.load();
  }

  switchTo(kind: WordKind): void {
    this.kind.set(kind);
    this.words.set([]);
    this.search.set('');
    this.seerFilter.set('');
    this.resetForm();
    this.load();
  }

  load(): void {
    const kind = this.kind();
    this.service.list(kind).subscribe({
      next: words => {
        // The tab may have changed while this was loading.
        if (kind === this.kind()) this.words.set(words);
      },
      error: err => this.fail(err, 'Failed to load words'),
    });
  }

  edit(w: BankWord): void {
    this.editingId.set(w.id);
    this.form = { word: w.word, hint: w.hint ?? '', seer_name: w.seer_name ?? this.seers[0] };
    window.scrollTo({ top: 0, behavior: 'smooth' });
  }

  resetForm(): void {
    this.editingId.set(null);
    this.form = { word: '', hint: '', seer_name: this.form.seer_name };
  }

  save(): void {
    const kind = this.kind();
    const body = kind === 'practice-words' ? { word: this.form.word } : { ...this.form };
    this.saving.set(true);
    this.service.save(kind, this.editingId(), body).subscribe({
      next: () => {
        this.saving.set(false);
        this.notify.show('success', 'Word saved');
        this.resetForm();
        this.load();
      },
      error: err => {
        this.saving.set(false);
        this.fail(err, 'Failed to save word');
      },
    });
  }

  remove(w: BankWord): void {
    if (!confirm(`Delete "${w.word}"?`)) return;
    this.service.delete(this.kind(), w.id).subscribe({
      next: () => {
        if (this.editingId() === w.id) this.resetForm();
        this.notify.show('success', 'Word deleted');
        this.load();
      },
      error: err => this.fail(err, 'Failed to delete word'),
    });
  }

  private fail(err: any, fallback: string): void {
    this.notify.show('error', err.error?.message || fallback);
  }
}
