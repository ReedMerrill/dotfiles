// Run a QSF's question JS in Node with Qualtrics.SurveyEngine stubbed, to test
// randomization and embedded data before import.
//
//   import { liveJs, run } from "<skill>/scripts/qualtrics-stub.mjs";
//   const js = liveJs(JSON.parse(fs.readFileSync("survey.qsf", "utf8")));
//   const s = run(js.my_tag, { Q_Language: "EN" });   // s = embedded data
//   run(js.my_tag, s);                                 // Back button: reload
//
// Like the server, run() first pipes ${e://Field/x} in the code as text from
// the store. Layouts:
//   "simple" (default): setJSEmbeddedData(k, v) stores "__js_" + k; the classic
//     getEmbeddedData/setEmbeddedData throw, so scripts still using them fail.
//   "classic": getEmbeddedData/setEmbeddedData read and write the store as is.
// console.error calls are collected in store.__errors. addOnload handlers run,
// then addOnPageSubmit handlers. `answer` is what getChoiceRecodeValue returns.
import vm from "node:vm";

// QuestionJS of live (non-trash) questions, by DataExportTag
export function liveJs(qsf) {
  const live = new Set(
    qsf.SurveyElements.filter((e) => e.Element === "BL")
      .flatMap((e) => Object.values(e.Payload))
      .filter((b) => b.Type !== "Trash")
      .flatMap((b) => b.BlockElements ?? [])
      .map((x) => x.QuestionID),
  );
  return Object.fromEntries(
    qsf.SurveyElements.filter((e) => e.Element === "SQ" && live.has(e.PrimaryAttribute)).map(
      (e) => [e.Payload.DataExportTag, e.Payload.QuestionJS],
    ),
  );
}

export function run(code, store = {}, { layout = "simple", displayed = true, answer } = {}) {
  store.__errors ??= [];
  const piped = code.replace(/\$\{e:\/\/Field\/([A-Za-z0-9_]+)\}/g, (_, f) => String(store[f] ?? ""));
  const unsupported = (name) => () => {
    throw new Error(name + " isn't supported in the Simple layout");
  };
  const onload = [];
  const submit = [];
  const SurveyEngine = {
    addOnload: (f) => onload.push(f),
    addOnReady: () => {},
    addOnUnload: () => {},
    addOnPageSubmit: (f) => submit.push(f),
  };
  if (layout === "simple") {
    Object.assign(SurveyEngine, {
      getEmbeddedData: unsupported("getEmbeddedData"),
      setEmbeddedData: unsupported("setEmbeddedData"),
      setJSEmbeddedData: (k, v) => {
        store["__js_" + k] = v;
      },
    });
  } else {
    Object.assign(SurveyEngine, {
      getEmbeddedData: (k) => store[k],
      setEmbeddedData: (k, v) => {
        store[k] = v;
      },
    });
  }
  const console = { log() {}, warn() {}, error: (...a) => store.__errors.push(a.join(" ")) };
  vm.runInNewContext(piped, { Qualtrics: { SurveyEngine }, console, Math, JSON });
  const ctx = {
    getQuestionDisplayed: () => displayed,
    getSelectedChoices: () => ["1"],
    getChoiceRecodeValue: () => answer,
    questionId: "QID0",
  };
  onload.forEach((f) => f.call(ctx));
  submit.forEach((f) => f.call(ctx));
  return store;
}
