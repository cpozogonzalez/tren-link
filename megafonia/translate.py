from pathlib import Path
import re
from accel import perf_cpu_count
import ctranslate2
from tokenizers import Tokenizer

directory = Path(__file__).parent / "models/nllb"
tokenizer = Tokenizer.from_file(str(directory/"tokenizer.json"))
translator = ctranslate2.Translator(str(directory), device="cpu", compute_type="int8", intra_threads=perf_cpu_count(), inter_threads=1)
languages = {"ca":"cat_Latn", "eu":"eus_Latn", "gl":"glg_Latn", "fr":"fra_Latn", "en":"eng_Latn"}

def translate(text):
    stop = re.fullmatch(r"(?:atención[,:.]?\s*)?próxima parada[,:.]?\s+(Córdoba|Puente Genil-Herrera|Antequera-Santa Ana|Antequera AV|Granada)\.?", text, re.I)
    if stop:
        labels = {"es":"Próxima parada", "ca":"Pròxima parada", "eu":"Hurrengo geltokia",
                  "gl":"Próxima parada", "fr":"Prochain arrêt", "en":"Next stop"}
        return {code: f"{label}, {stop.group(1)}." for code,label in labels.items()}
    transfer = re.fullmatch(r"Transbordo en ([\w -]+)[.,] (?:en el )?coche (\d+),? a las (\d{1,2}:\d{2})\.?", text, re.I)
    if transfer:
        station, coach, hour = transfer.groups()
        return {
            "es": text,
            "ca": f"Transbordament a {station}, cotxe {coach}, a les {hour}.",
            "eu": f"Tren-aldaketa ({station}), {coach}. bagoia, {hour}.",
            "gl": f"Transbordo en {station}, coche {coach}, ás {hour}.",
            "fr": f"Correspondance à {station}, voiture {coach}, à {hour}.",
            "en": f"Change trains at {station}, coach {coach}, at {hour}.",
        }
    standard = departure(text)
    if standard:
        return standard
    source = ["spa_Latn", *tokenizer.encode(text, add_special_tokens=False).tokens, "</s>"]
    outputs = translator.translate_batch([source]*len(languages),
        target_prefix=[[tag] for tag in languages.values()], beam_size=2, max_decoding_length=220)
    result = {"es":text}
    for lang, output in zip(languages,outputs):
        ids = [tokenizer.token_to_id(t) for t in output.hypotheses[0][1:]]
        result[lang] = tokenizer.decode(ids).strip()
    if re.search(r"\bv[ií]a\s+\d",text,re.I):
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
        "ca": f"El tren amb destinació a {station} sortirà per la via {track}" + (f" a les {time}" if hour else "") + (" per obres" if works else "") + ".",
        "eu": ( "Lanak direla eta, " if works else "") + f"{station} helmuga duen trena {track}. bidetik aterako da" + (f", {time}ean" if hour else "") + ".",
        "gl": f"O tren con destino a {station} sairá pola vía {track}" + (f" ás {time}" if hour else "") + (" por obras" if works else "") + ".",
        "fr": f"Le train à destination de {station} partira de la voie {track}" + (f" à {time}" if hour else "") + (" en raison de travaux" if works else "") + ".",
        "en": f"The train to {station} will depart from platform {track}" + (f" at {time}" if hour else "") + (" due to engineering works" if works else "") + ".",
    }
