import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vinhhung_app/models/chat_models.dart';
import 'package:vinhhung_app/screens/chat/chat_calls.dart';
import 'package:vinhhung_app/screens/chat/chat_workspace.dart';

ChatConversation conv(int id,{String type='nhom',int n=0,int support=0}) =>
 ChatConversation(id:id, ten:'Đội số $id',loai:type,soTinChuaDoc:n,
   soTinChuaDocHotro:support,soThanhVien:5,lastMessagePreview:'Kiểm tra');
ChatGroupMember person(int id,String role,{bool online=false}) => ChatGroupMember.fromJson({
 'customer_id':id, 'name':'Đồng đội $id', 'email':'mau$id@example.invalid', 'vai_tro':role,'dang_online':online
});
void main(){
  test('Không lộ hội thoại đã ẩn khi gõ một phần tên hoặc nội dung',() {
    final rows=[conv(1),conv(2,n:1),conv(3,type:'oa',support:2),conv(4,type:'ca_nhan')];
    List<int> run(InboxTab tab,[String q='']) => inboxRows(rows,tab:tab,query:q,
      hidden:{1,2},stars:{1,4},pins:{4}).map((e)=>e.id).toList();
    expect(run(InboxTab.all),[3,4,2]);
    expect(run(InboxTab.all,'kiem tra'),[3,4,2]);
    expect(run(InboxTab.all,'doi so 1'),[1]);
    expect(run(InboxTab.hidden,'doi'),[1,2]);
    expect(run(InboxTab.unread),[3,2]);
    expect(run(InboxTab.official),[3]);
    expect(run(InboxTab.favorite),[4]);
    expect(run(InboxTab.group),[2]);
    expect(run(InboxTab.direct),[4]);
  });
  test('Lọc trạng thái và chức danh, bỏ dấu khi tìm tên',(){
    final people=[person(1,'truong_nhom'),person(2,'pho_nhom'),person(3,'thanh_vien',online:true)];
    expect(filterMembers(people,2,'pho nhom').single.customerId,2);
    expect(filterMembers(people,1,'dong doi').single.customerId,3);
    expect(filterMembers(people,0,'mau1@').single.customerId,1);
  });
  test('Không tự loại mình, loại trưởng nhóm hoặc phó cùng cấp',(){
    bool allow(String role,String target,{bool admin=false,int id=2})=>canRemoveMember(
      actor:1,role:role,admin:admin,target:person(id,target));
    expect(allow('truong_nhom','thanh_vien',id:1),isFalse);
    expect(allow('pho_nhom','pho_nhom'),isFalse);
    expect(allow('pho_nhom','thanh_vien'),isTrue);
    expect(allow('pho_nhom','truong_nhom',admin:true),isFalse);
    expect(allow('truong_nhom','pho_nhom'),isTrue);
    expect(allow('thanh_vien','thanh_vien'),isFalse);
  });
  test('Hai lần bấm gọi đồng thời chỉ mở một vé và có thể gọi tiếp',() async {
    final ticket=Completer<Map<String,dynamic>>();
    var n=0;
    Future<Map<String,dynamic>> request(int id,String op){n++;return ticket.future;}
    Future<bool> open(Uri u)async=>true;
    final a=moCuocGoi(5,'video',request,open:open);
    expect(await moCuocGoi(5,'audio',request,open:open),isFalse);
    expect(n,1);
    ticket.complete({'success':true,'ticket':'f'*64});
    expect(await a,isTrue);
    expect(await moCuocGoi(5,'join',request,open:open),isTrue);
    expect(await moCuocGoi(5,'invalid',request,open:open),isFalse);
    expect(n,2);
  });
  test('Phòng hẹn phải có thời gian hợp lệ',(){
    expect(()=>CallRoom.read({'success':true,'conversation':{'id':7},'room':{'mode':'video','state':'scheduled'}},7),throwsFormatException);
  });
  testWidgets('Chuyển cuộc trò chuyện khi đang chờ vé sẽ hủy mở phòng', (t) async{
    final pending=Completer<Map<String,dynamic>>();
    int count=0;
    Widget page(int id)=>MaterialApp(home:Scaffold(body:NutGoiTieuDe(conversation:conv(id,type:'ca_nhan'),
      request:(_,__)=>pending.future,open:(u)async{count++;return true;})));
    await t.pumpWidget(page(1));
    await t.tap(find.byKey(const ValueKey('call-video')));
    await t.pumpWidget(page(2));
    pending.complete({'success':true,'ticket':'e'*64});
    await t.pumpAndSettle();
    expect(count,0);
    expect(t.takeException(),isNull);
  });
}
