import { Injectable, inject } from '@angular/core';
import { HttpClient } from '@angular/common/http';
import { Observable } from 'rxjs';
import { environment } from '../../environments/environment';

export type WordKind = 'practice-words' | 'yappu-seer-words';

export interface BankWord {
  id: number;
  word: string;
  hint?: string;
  seer_name?: string;
}

@Injectable({ providedIn: 'root' })
export class WordBankService {
  private http = inject(HttpClient);
  private base = `${environment.apiUrl}/admin`;

  list(kind: WordKind): Observable<BankWord[]> {
    return this.http.get<BankWord[]>(`${this.base}/${kind}`);
  }

  save(kind: WordKind, id: number | null, body: Partial<BankWord>): Observable<BankWord> {
    return id === null
      ? this.http.post<BankWord>(`${this.base}/${kind}`, body)
      : this.http.put<BankWord>(`${this.base}/${kind}/${id}`, body);
  }

  delete(kind: WordKind, id: number): Observable<void> {
    return this.http.delete<void>(`${this.base}/${kind}/${id}`);
  }
}
