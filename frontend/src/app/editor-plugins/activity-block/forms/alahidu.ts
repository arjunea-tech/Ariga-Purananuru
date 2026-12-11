function addField(parent: HTMLElement, label: string, control: HTMLElement): void {
  const group = document.createElement('div');
  group.classList.add('activity-form-group');
  const lbl = document.createElement('label');
  lbl.className = 'activity-editor-label';
  lbl.textContent = label;
  group.append(lbl, control);
  parent.appendChild(group);
}

export function renderAlahiduForm(
  parent: HTMLDivElement,
  data: any,
  renderExplanationInput: (parent: HTMLDivElement, data: any) => void
): void {
  // The student apps build these three games from the seer word bank; of the
  // stored data they use only the question, and fix_thalai not even that.
  if (data.type !== 'alahidu_true_false') {
    const note = document.createElement('p');
    note.className = 'activity-helper-text';
    note.textContent = 'இந்த விளையாட்டின் சொற்கள் Word Bank → சீர் சொற்கள் பட்டியலிலிருந்து தானாக எடுக்கப்படுகின்றன. சொற்களை மாற்ற Word Bank பக்கத்தைப் பயன்படுத்தவும்.';
    parent.appendChild(note);
  }
  if (data.type === 'alahidu_fix_thalai') return;

  const question = document.createElement('input');
  question.type = 'text';
  question.className = 'activity-input-text';
  question.value = data.question || '';
  question.addEventListener('input', () => { data.question = question.value; });
  addField(parent, 'கேள்வி (Question)', question);

  if (data.type !== 'alahidu_true_false') return;

  const statement = document.createElement('textarea');
  statement.className = 'activity-textarea';
  statement.rows = 3;
  statement.value = data.statement || '';
  statement.addEventListener('input', () => { data.statement = statement.value; });
  addField(parent, 'கூற்று (Statement)', statement);

  const answer = document.createElement('select');
  answer.className = 'activity-editor-select';
  answer.add(new Option('சரி (True)', 'true'));
  answer.add(new Option('தவறு (False)', 'false'));
  answer.value = String(data.isTrue !== false);
  answer.addEventListener('change', () => { data.isTrue = answer.value === 'true'; });
  addField(parent, 'சரியான விடை (Answer)', answer);

  renderExplanationInput(parent, data);
}
