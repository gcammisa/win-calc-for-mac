#include "include/EngineBridge.h"
#include "../../vendor/CalcManager/CalculatorManager.h"
#include "../../vendor/CalcManager/CalculatorResource.h"
#include "../../vendor/CalcManager/Command.h"
#include <codecvt>
#include <locale>
#include <map>
#include <sstream>
#include <cstring>
using namespace CalculationManager;
static std::string utf8(const std::wstring &s) { return std::wstring_convert<std::codecvt_utf8<wchar_t>>{}.to_bytes(s); }
class Resources final : public IResourceProvider {
public:
 std::wstring GetCEngineString(std::wstring_view id) override {
  if(id == L"sDecimal") return L".";
  if(id == L"sThousand") return L",";
  if(id == L"sGrouping") return L"3;0";
  static const std::map<std::wstring, std::wstring> strings = {
#include "EngineResources.inc"
  };
  auto it = strings.find(std::wstring(id)); return it == strings.end() ? std::wstring(id) : it->second;
 }
};
class Session final : public ICalcDisplay {
public:
 Resources resources;
 std::vector<std::wstring> memory;
 std::string display = "0", expression, scratch;
 bool error = false;
 unsigned historyRevision = 0;
 unsigned eventRevision = 0;
 int eventCode = 0;
 bool replaying = false;
 void event(int code) { if(!replaying) { eventCode=code; ++eventRevision; } }
 CalculatorManager manager;
 Session(): manager(this, &resources) { manager.SetStandardMode(); }
 void SetPrimaryDisplay(const std::wstring &s, bool e) override { display=utf8(s); error=e; }
 void SetIsInError(bool e) override { error=e; }
 void SetExpressionDisplay(const std::shared_ptr<std::vector<std::pair<std::wstring,int>>> &tokens, const std::shared_ptr<std::vector<std::shared_ptr<IExpressionCommand>>> &) override {
  expression.clear(); if(tokens) for(auto &t:*tokens) expression += utf8(t.first);
 }
 void SetParenthesisNumber(unsigned) override {}
 void OnNoRightParenAdded() override { event(2); }
 void MaxDigitsReached() override { event(1); }
 void BinaryOperatorReceived() override {}
 void OnHistoryItemAdded(unsigned) override { if(!replaying) ++historyRevision; }
 void SetMemorizedNumbers(const std::vector<std::wstring>& values) override { memory = values; }
 void MemoryItemChanged(unsigned) override { event(3); }
 void InputChanged() override {}
};
static Session &session(void *p) { return *static_cast<Session *>(p); }
void *calc_create() { return new Session; }
void calc_destroy(void *p) { delete static_cast<Session *>(p); }
void calc_send(void *p,int c) { auto &s=session(p); s.manager.SendCommand(static_cast<Command>(c)); s.manager.SetMemorizedNumbersString(); }
void calc_mode(void *p,int m) { auto &s=session(p); s.manager.Reset(false); if(m==1) s.manager.SetScientificMode(); else if(m==2) s.manager.SetProgrammerMode(); else s.manager.SetStandardMode(); s.manager.SetMemorizedNumbersString(); }
const char *calc_display(void *p) { return session(p).display.c_str(); }
const char *calc_expression(void *p) { return session(p).expression.c_str(); }
int calc_error(void *p) { return session(p).error; }
const char *calc_radix(void *p,unsigned r) { auto &s=session(p); s.scratch=utf8(s.manager.GetResultForRadix(r,64,false)); return s.scratch.c_str(); }
unsigned calc_history_revision(void *p) { return session(p).historyRevision; }
unsigned calc_history_count(void *p) { return (unsigned)session(p).manager.GetHistoryItems().size(); }
const char *calc_history_expression(void *p,unsigned i) { auto &s=session(p); s.scratch=utf8(s.manager.GetHistoryItem(i)->historyItemVector.expression); return s.scratch.c_str(); }
const char *calc_history_result(void *p,unsigned i) { auto &s=session(p); s.scratch=utf8(s.manager.GetHistoryItem(i)->historyItemVector.result); return s.scratch.c_str(); }
void calc_history_clear(void *p) { session(p).manager.ClearHistory(); }

unsigned calc_memory_count(void *p) { return (unsigned)session(p).memory.size(); }
const char *calc_memory_value(void *p,unsigned i) { auto &s=session(p); s.scratch = i < s.memory.size() ? utf8(s.memory[i]) : ""; return s.scratch.c_str(); }
void calc_memory_action(void *p,int action,unsigned i) {
 auto &s=session(p);
 if(action==0) s.manager.MemorizeNumber();
 else if(action==5) s.manager.MemorizedNumberClearAll();
 else if(action==2) s.manager.MemorizedNumberAdd(i);
 else if(action==3) s.manager.MemorizedNumberSubtract(i);
 else if(i<s.memory.size()) {
  if(action==1) s.manager.MemorizedNumberLoad(i);
  else if(action==4) s.manager.MemorizedNumberClear(i);
 }
 s.manager.SetMemorizedNumbersString();
}

static std::vector<int> flatten(const std::vector<std::shared_ptr<IExpressionCommand>>& source) {
 std::vector<int> result;
 for(const auto &item:source) {
  switch(item->GetCommandType()) {
   case CommandType::OperandCommand: {
    auto operand=std::dynamic_pointer_cast<IOpndCommand>(item);
    bool negative=operand->IsNegative();
    for(int code:*operand->GetCommands()) {
     result.push_back(code);
     if(negative && code!=130) { result.push_back(80); negative=false; }
    }
    break;
   }
   case CommandType::UnaryCommand: {
    auto unary=std::dynamic_pointer_cast<IUnaryCommand>(item);
    for(int code:*unary->GetCommands()) result.push_back(code);
    break;
   }
   case CommandType::BinaryCommand: result.push_back(std::dynamic_pointer_cast<IBinaryCommand>(item)->GetCommand()); break;
   case CommandType::Parentheses: result.push_back(std::dynamic_pointer_cast<IParenthesisCommand>(item)->GetCommand()); break;
  }
 }
 return result;
}
static const char *commandString(Session &s,const std::vector<int> &commands) {
 std::ostringstream out;
 for(size_t i=0;i<commands.size();++i) { if(i) out<<','; out<<commands[i]; }
 s.scratch=out.str(); return s.scratch.c_str();
}
const char *calc_history_commands(void *p,unsigned index) {
 auto &s=session(p); const auto &items=s.manager.GetHistoryItems();
 if(index>=items.size()) { s.scratch.clear(); return s.scratch.c_str(); }
 return commandString(s,flatten(*items[index]->historyItemVector.spCommands));
}
const char *calc_state_commands(void *p) { auto &s=session(p); return commandString(s,flatten(s.manager.GetDisplayCommandsSnapshot())); }
static bool safeCommand(int c) {
 return (c>=80 && c<=84) || (c>=86 && c<=121) || (c>=127 && c<=146)
  || (c>=202 && c<=208) || (c>=313 && c<=324) || (c>=400 && c<=417)
  || (c>=500 && c<=502) || c==505 || c==601 || (c>=700 && c<=763);
}
int calc_replay(void *p,const int *commands,unsigned count,int mode,int angle) {
 if(count>8192 || (count && !commands) || mode<0 || mode>2 || angle<321 || angle>323) return 0;
 for(unsigned i=0;i<count;++i) if(!safeCommand(commands[i])) return 0;
 auto &s=session(p); s.replaying=true;
 try {
  calc_mode(p,mode);
  if(mode==1) s.manager.SendCommand(static_cast<Command>(angle));
  for(unsigned i=0;i<count;++i) s.manager.SendCommand(static_cast<Command>(commands[i]));
  s.manager.SetMemorizedNumbersString();
  s.replaying=false; return 1;
 } catch(...) { s.replaying=false; s.manager.SendCommand(Command::CommandCLEAR); return 0; }
}
int calc_input_empty(void *p) { return session(p).manager.IsInputEmpty(); }
unsigned calc_event_revision(void *p) { return session(p).eventRevision; }
int calc_event_code(void *p) { return session(p).eventCode; }
static void writeNumber(std::ostream &out,const CalcEngine::Number &number) {
 out<<number.Sign()<<' '<<number.Exp()<<' '<<number.Mantissa().size()<<' ';
 for(auto digit:number.Mantissa()) out<<digit<<' ';
}
const char *calc_memory_export(void *p) {
 auto &s=session(p); std::ostringstream out;
 const auto &values=s.manager.GetMemoryValues(); out<<"MC1 "<<values.size()<<' ';
 for(const auto &value:values) { writeNumber(out,value.P()); writeNumber(out,value.Q()); }
 s.scratch=out.str(); return s.scratch.c_str();
}
static bool readNumber(std::istream &in,CalcEngine::Number &result) {
 int sign=0, exponent=0; unsigned count=0;
 if(!(in>>sign>>exponent>>count) || (sign!=1 && sign!=-1) || exponent < -2048 || exponent > 2048 || count==0 || count>4096) return false;
 std::vector<uint32_t> digits; digits.reserve(count);
 for(unsigned i=0;i<count;++i) { uint64_t digit; if(!(in>>digit) || digit>=0x80000000ULL) return false; digits.push_back(static_cast<uint32_t>(digit)); }
 result=CalcEngine::Number(sign,exponent,digits); return true;
}
int calc_memory_import(void *p,const char *text) {
 if(!text || strnlen(text,1000001)>1000000) return 0;
 std::istringstream in(text); std::string version; unsigned count;
 if(!(in>>version>>count) || version!="MC1" || count>100) return 0;
 std::vector<CalcEngine::Rational> values; values.reserve(count);
 for(unsigned i=0;i<count;++i) {
  CalcEngine::Number numerator,denominator;
  if(!readNumber(in,numerator) || !readNumber(in,denominator) || denominator.IsZero()) return 0;
  values.emplace_back(numerator,denominator);
 }
 in>>std::ws; if(!in.eof()) return 0;
 auto &s=session(p); auto old=s.manager.GetMemoryValues();
 try { s.manager.RestoreMemoryValues(values); return 1; }
 catch(...) { s.manager.RestoreMemoryValues(old); return 0; }
}
