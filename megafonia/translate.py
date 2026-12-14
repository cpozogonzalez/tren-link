from pathlib import Path
import re
from accel import perf_cpu_count
import ctranslate2
from tokenizers import Tokenizer

directory = Path(__file__).parent / "models/nllb"
tokenizer = Tokenizer.from_file(str(directory/"tokenizer.json"))
translator = ctranslate2.Translator(str(directory), device="cpu", compute_type="int8", intra_threads=perf_cpu_count(), inter_threads=1)
languages = {
    "gl": "glg_Latn",
    "ja": "jpn_Jpan",
}

def translate_template(text):
    stop = re.fullmatch(
        r"(?:atenci[oó]n[,:.]?\s*)?pr[oó]xima parada[,:.]?\s+"
        r"(C[oó]rdoba|Puente Genil-Herrera|Antequera-Santa Ana|Antequera AV|Granada|Madrid Atocha|Madrid Chamart[ií]n)\.?",
        text.strip(),
        re.I,
    )
    if stop:
        station = stop.group(1)
        return {
            "es": f"Próxima parada, {station}.",
            "gl": f"Próxima parada, {station}.",
            "ja": f"次の停車駅、{station}。",
        }
    transfer = re.fullmatch(r"Transbordo en ([\w -]+)[.,] (?:en el )?coche (\d+),? a las (\d{1,2}:\d{2})\.?", text.strip(), re.I)
    if transfer:
        station, coach, hour = transfer.groups()
        return {
            "es": text.strip(),
            "gl": f"Transbordo en {station}, coche {coach}, ás {hour}.",
            "ja": f"{station} で乗り換え、{coach}号車、{hour}発。",
        }
    return departure(text.strip())


def translate(text):
    template = translate_template(text)
    if template:
        return template
    source = ["spa_Latn", *tokenizer.encode(text, add_special_tokens=False).tokens, "</s>"]
    outputs = translator.translate_batch([source]*len(languages),
        target_prefix=[[tag] for tag in languages.values()], beam_size=2, max_decoding_length=220)
    result = {"es":text}
    for lang, output in zip(languages,outputs):
        ids = [tokenizer.token_to_id(t) for t in output.hypotheses[0][1:]]
        result[lang] = tokenizer.decode(ids).strip()
    if "en" in result and re.search(r"\bv[ií]a\s+\d",text,re.I):
        result["en"]=re.sub(r"\b(?:via (?:the |route )?|on route |by way of )(\d+)\b",r"from platform \1",result["en"],flags=re.I)
    return result

# Terminal names remain literal in common departure announcements.
def departure(text):
    match = re.fullmatch(
        r"(?:atención[,:.]?\s*)?el tren (?:con destino a|hacia|a) (.+?) "
        r"saldrá por la vía (\d+)(?: a las (\d{1,2}:\d{2}))?(?: (por obras(?: en la vía)?))?\.?",
        text, re.I)
    if not match:
        return None
    station, track, hour, works = match.groups()
    time = hour or ""
    return {
        "es": text,
        "gl": f"O tren con destino a {station} sairá pola vía {track}" + (f" ás {time}" if hour else "") + (" por obras" if works else "") + ".",
        "ja": f"{station} 行きの列車は {track} 番線から発車します" + (f"（{time}）" if hour else "") + ("（工事のため）" if works else "") + "。",
    }
