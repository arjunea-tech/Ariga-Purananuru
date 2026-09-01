import { Component, Input, Output, EventEmitter, OnInit, OnChanges, SimpleChanges, signal, inject } from '@angular/core';

import { AudioService } from '../../../services/audio.service';

export interface EetruSeerItem {
  id: number;
  seer: string;          // E.g. 'உலகு'
  asaiBreakdown: string; // E.g. 'உ-லகு'
  asaiType: 'நேர்' | 'நிரை' | 'நேர்பு' | 'நிரைபு';
  vaibaadu: 'நாள்' | 'மலர்' | 'காசு' | 'பிறப்பு';
  kuralNo?: number;
  lineSnippet?: string;  // E.g. 'பகவன் முதற்றே உலகு'
  explanation: string;
}

export interface EetruOption {
  vaibaadu: 'நாள்' | 'மலர்' | 'காசு' | 'பிறப்பு';
  asaiType: string;
  icon: string;
}

@Component({
  selector: 'app-yappu-eetru-seer',
  standalone: true,
  imports: [],
  templateUrl: './yappu-eetru-seer.html',
  styleUrls: ['./yappu-eetru-seer.css']
})
export class YappuEetruSeerComponent implements OnInit, OnChanges {
  private audioService = inject(AudioService);

  @Input() activity: any;
  @Output() answered = new EventEmitter<{ isCorrect: boolean; score: number; total: number }>();

  // Signals
  currentIndex = signal<number>(0);
  score = signal<number>(0);
  total = signal<number>(0);
  streak = signal<number>(0);
  maxQuestions = signal<number>(5);

  currentQuestion = signal<EetruSeerItem | null>(null);
  selectedOption = signal<string | null>(null);

  isAnswered = signal<boolean>(false);
  isCorrect = signal<boolean | null>(null);
  showExplanation = signal<boolean>(false);
  gameCompleted = signal<boolean>(false);

  allFormulaOptions: EetruOption[] = [
    { vaibaadu: 'நாள்', asaiType: 'நேர்', icon: '☀️' },
    { vaibaadu: 'மலர்', asaiType: 'நிரை', icon: '🌸' },
    { vaibaadu: 'காசு', asaiType: 'நேர்பு', icon: '🪙' },
    { vaibaadu: 'பிறப்பு', asaiType: 'நிரைபு', icon: '🌱' }
  ];

  defaultDataset: EetruSeerItem[] = [
    { id: 1, seer: 'உலகு', asaiBreakdown: 'உ-லகு', asaiType: 'நிரைபு', vaibaadu: 'பிறப்பு', kuralNo: 1, lineSnippet: 'பகவன் முதற்றே உலகு', explanation: "'உலகு' நிரை அசை + குற்றியலுகரம் இணைந்து 'நிரைபு' ஆகி 'பிறப்பு' வாய்ப்பாடு ஆகும்." },
    { id: 2, seer: 'நாள்', asaiBreakdown: 'நாள்', asaiType: 'நேர்', vaibaadu: 'நாள்', kuralNo: 38, lineSnippet: 'வீழ்நாள் படாஅமை', explanation: "'நாள்' நெடில் ஒற்று இணைந்து (நேர் அசை) 'நாள்' வாய்ப்பாடு ஆகும்." },
    { id: 3, seer: 'மலர்', asaiBreakdown: 'ம-லர்', asaiType: 'நிரை', vaibaadu: 'மலர்', kuralNo: 3, lineSnippet: 'மலர்மிசை ஏகினான்', explanation: "'மலர்' இரு குறில் இணைந்து ஒற்று பெற்று (நிரை அசை) 'மலர்' வாய்ப்பாடு ஆகும்." },
    { id: 4, seer: 'காசு', asaiBreakdown: 'கா-சு', asaiType: 'நேர்பு', vaibaadu: 'காசு', kuralNo: 50, lineSnippet: 'வகுத்தான் கூற்று', explanation: "'காசு' நேர் அசை + குற்றியலுகரம் இணைந்து 'நேர்பு' ஆகி 'காசு' வாய்ப்பாடு ஆகும்." },
    { id: 5, seer: 'பிறப்பு', asaiBreakdown: 'பிறப்-பு', asaiType: 'நிரைபு', vaibaadu: 'பிறப்பு', kuralNo: 10, lineSnippet: 'பிறவிப் பெருங்கடல்', explanation: "'பிறப்பு' நிரை அசை + குற்றியலுகரம் இணைந்து 'நிரைபு' ஆகி 'பிறப்பு' வாய்ப்பாடு ஆகும்." },
    { id: 6, seer: 'தக', asaiBreakdown: 'த-க', asaiType: 'நிரை', vaibaadu: 'மலர்', kuralNo: 391, lineSnippet: 'நிற்க அதற்குத் தக', explanation: "'தக' இரு குறில் இணைந்து (நிரை அசை) 'மலர்' வாய்ப்பாடு ஆகும்." },
    { id: 7, seer: 'தார்', asaiBreakdown: 'தார்', asaiType: 'நேர்', vaibaadu: 'நாள்', kuralNo: 26, lineSnippet: 'செயற்கரிய செய்கலா தார்', explanation: "'தார்' நெடில் ஒற்று பெற்று (நேர் அசை) 'நாள்' வாய்ப்பாடு ஆகும்." }
  ];

  shuffledQuestions = signal<EetruSeerItem[]>([]);
  private autoAdvanceTimer: any = null;

  ngOnInit(): void {
    this.initGame();
  }

  ngOnChanges(changes: SimpleChanges): void {
    if (changes['activity']) {
      this.initGame();
    }
  }

  initGame(): void {
    this.clearAutoAdvanceTimer();
    this.score.set(0);
    this.total.set(0);
    this.streak.set(0);
    this.currentIndex.set(0);
    this.gameCompleted.set(false);

    const rawQuestions = (this.activity?.questions && this.activity.questions.length > 0)
      ? this.activity.questions
      : this.defaultDataset;

    // Shuffle questions randomly
    const shuffled = [...rawQuestions]
      .sort(() => Math.random() - 0.5)
      .slice(0, this.maxQuestions());
    this.shuffledQuestions.set(shuffled);

    this.loadQuestion();
  }

  loadQuestion(): void {
    this.clearAutoAdvanceTimer();
    const questions = this.shuffledQuestions();
    if (this.currentIndex() >= questions.length) {
      this.gameCompleted.set(true);
      this.answered.emit({
        isCorrect: true, // Activity completed
        score: this.score(),
        total: this.total()
      });
      return;
    }

    const q = questions[this.currentIndex()];
    this.currentQuestion.set(q);
    this.selectedOption.set(null);
    this.isAnswered.set(false);
    this.isCorrect.set(null);
    this.showExplanation.set(false);
  }

  selectOption(opt: EetruOption): void {
    if (this.isAnswered()) return;

    const q = this.currentQuestion();
    if (!q) return;

    this.selectedOption.set(opt.vaibaadu);
    this.isAnswered.set(true);

    const isRight = opt.vaibaadu === q.vaibaadu;
    this.isCorrect.set(isRight);
    this.total.update(t => t + 1);

    if (isRight) {
      this.audioService.playSuccess();
      this.score.update(s => s + 1);
      this.streak.update(st => st + 1);
    } else {
      this.audioService.playError();
      this.streak.set(0);
    }

    // Advance to next question automatically after 1200ms flash
    this.autoAdvanceTimer = setTimeout(() => {
      this.nextQuestion();
    }, 1200);
  }

  nextQuestion(): void {
    this.clearAutoAdvanceTimer();
    this.currentIndex.update(i => i + 1);
    this.loadQuestion();
  }

  restartGame(): void {
    this.initGame();
  }

  private clearAutoAdvanceTimer(): void {
    if (this.autoAdvanceTimer) {
      clearTimeout(this.autoAdvanceTimer);
      this.autoAdvanceTimer = null;
    }
  }
}
