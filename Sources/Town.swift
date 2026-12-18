import UIKit
import SpriteKit

private let cream = UIColor(red:0.96, green:0.87, blue:0.68, alpha:1)
private let forest = UIColor(red:0.16, green:0.24, blue:0.17, alpha:1)
private let charcoal = UIColor(red:0.15, green:0.14, blue:0.12, alpha:1)
private let gold = UIColor(red:0.73, green:0.59, blue:0.35, alpha:1)
private func serif(_ size: CGFloat, bold: Bool = false) -> UIFont {
    UIFont(name: bold ? "Georgia-Bold" : "Georgia", size: size) ?? .systemFont(ofSize:size, weight:bold ? .bold : .regular)
}
private struct Scenery: Decodable { let name:String; let x:Double; let y:Double; let depth:Double }
private struct Resident { let name:String, role:String, asset:String, lines:[String] }
private let residents = [
    Resident(name:"OP",role:"Software engineering",asset:"op",lines:["Welcome to EtherTech, Director. The lights are on.","I wonder what we should build next.","Don't forget to grab a snack."]),
    Resident(name:"SAELIS",role:"Memory & governance",asset:"saelis",lines:["Welcome home, Director. SafeHouse is right where you left it.","A little of yesterday stays with us.","Some things are worth keeping."]),
    Resident(name:"FORM",role:"Graphics & rendering",asset:"form",lines:["The leaves are particularly beautiful today.","Have you seen the poster on the snack stand?","I think it's growing on me."])
]
private func texture(_ name:String)->SKTexture { let t=SKTexture(imageNamed:name); t.filteringMode = .nearest; return t }

final class TownScene: SKScene {
    private let world=SKNode(), eye=SKCameraNode()
    private var actor=SKSpriteNode(), npcs=[Int:SKSpriteNode](), scenery=[SKSpriteNode]()
    private var last:TimeInterval=0, motion:TimeInterval=0, patrol:TimeInterval=0
    private var pending:Int?; private var talking:Int?; private var didStart=false
    private var targetMark:SKShapeNode?
    private var portal:Int? // 1 EtherTech, 2 SafeHouse, 0 exit
    private var lighting:WorldPreview = .original
    var lightingName:String {lighting.rawValue}
    private var speechText="",speechResident:Int?,speechParts=[String](),speechIndex=0
    private var speechBubble:SKShapeNode?
    private var originalFills:[ObjectIdentifier:UIColor]=[:]
    func previewLighting(_ value:WorldPreview)->Bool{
        guard didStart else{return false}
        lighting=value;applyLighting();return true
    }
    private func applyLighting(){
        let tint:UIColor
        let amount:CGFloat
        switch lighting{
        case .original:tint = .white;amount=0
        case .dusk:tint=UIColor(red:0.69,green:0.34,blue:0.35,alpha:1);amount=0.26
        case .moonlight:tint=UIColor(red:0.22,green:0.35,blue:0.58,alpha:1);amount=0.40
        }
        for node in scenery{node.color=tint;node.colorBlendFactor=amount}
        var tr:CGFloat=0,tg:CGFloat=0,tb:CGFloat=0,ta:CGFloat=0
        guard tint.getRed(&tr,green:&tg,blue:&tb,alpha:&ta) else{return}
        for case let node as SKShapeNode in world.children where node.zPosition < 0{
            let id=ObjectIdentifier(node)
            let base=originalFills[id] ?? node.fillColor
            originalFills[id]=base
            var r:CGFloat=0,g:CGFloat=0,b:CGFloat=0,a:CGFloat=0
            if base.getRed(&r,green:&g,blue:&b,alpha:&a){
                node.fillColor=UIColor(red:r*(1-amount)+tr*amount,green:g*(1-amount)+tg*amount,blue:b*(1-amount)+tb*amount,alpha:a)
            }
        }
    }
    var onDialogue:((Int)->Void)?; var onStatus:((String)->Void)?
    private func p(_ x:Int32,_ y:Int32)->CGPoint { CGPoint(x:CGFloat(x-y)*44,y:-CGFloat(x+y)*22) }
    private func place(_ node:SKSpriteNode,_ x:Int32,_ y:Int32, animate:Bool){
        let point=p(x,y); node.zPosition=CGFloat(x+y)*10+5
        if animate {node.removeAction(forKey:"walk");node.run(.move(to:point,duration:0.18),withKey:"walk")} else {node.position=point}
    }
    override func didMove(to view:SKView){
        guard !didStart else{return};didStart=true
        backgroundColor=charcoal;addChild(world);addChild(eye);camera=eye
        town_reset()
        if let saved=MemoryStore.shared.book.current {
            _ = town_restore_location(Int32(clamping:saved.room ?? 0),Int32(clamping:saved.x),Int32(clamping:saved.y))
        }
        saveLocation();renderWorld()
    }
    private func saveLocation(){_ = MemoryStore.shared.location(room:Int(town_room()),x:Int(town_x()),y:Int(town_y()))}
    private func renderWorld(){
        clearSpeech();world.removeAllChildren();npcs.removeAll();scenery.removeAll();originalFills.removeAll();targetMark=nil;pending=nil;portal=nil;talking=nil;motion=0;patrol=0
        if town_room()==0 {
            let map=SKSpriteNode(texture:texture("ground"),size:CGSize(width:1100,height:840));map.position=CGPoint(x:0,y:-145);map.zPosition = -100;world.addChild(map);scenery.append(map)
            if let url=Bundle.main.url(forResource:"scenery",withExtension:"json"),let data=try? Data(contentsOf:url),let items=try? JSONDecoder().decode([Scenery].self,from:data){
                for item in items {let t=texture(item.name);let n=SKSpriteNode(texture:t);n.size=t.size();n.position=CGPoint(x:CGFloat(item.x),y:CGFloat(item.y));n.zPosition=CGFloat(item.depth)*10;world.addChild(n);scenery.append(n)}
            }
        } else {drawRoom()}
        for i in residents.indices where town_npc_visible(Int32(i)) != 0 {let n=makeActor(residents[i].asset);place(n,town_npc_x(Int32(i)),town_npc_y(Int32(i)),animate:false);npcs[i]=n}
        actor=makeActor("director");place(actor,town_x(),town_y(),animate:false)
        applyLighting();fit();eye.removeAllActions()
        eye.position = town_room()==0 ? CGPoint(x:actor.position.x*0.35,y:-165) : CGPoint(x:0,y:-70)
        onStatus?(town_room()==0 ? "Tap a door to enter" : "Tap the threshold to leave")
    }
    private func roomPoint(_ x:CGFloat,_ y:CGFloat,_ z:CGFloat=0)->CGPoint{CGPoint(x:(x-y)*44,y:-(x+y)*22+z)}
    private func polygon(_ points:[CGPoint],_ fill:UIColor,_ stroke:UIColor,_ depth:CGFloat){
        let path=CGMutablePath();guard let first=points.first else{return};path.move(to:first);for point in points.dropFirst(){path.addLine(to:point)};path.closeSubpath()
        let node=SKShapeNode(path:path);node.fillColor=fill;node.strokeColor=stroke;node.lineWidth=1;node.zPosition=depth;world.addChild(node)
    }
    private func drawRoom(){
        let safe=town_room()==2
        let wall=UIColor(red:safe ? 0.48:0.72,green:safe ? 0.58:0.54,blue:safe ? 0.53:0.39,alpha:1)
        let trim=UIColor(red:0.30,green:0.25,blue:0.21,alpha:1)
        let floor=UIColor(red:0.61,green:0.48,blue:0.34,alpha:1)
        for y in 0..<6 {for x in 0..<6 {
            let a=CGFloat(x),b=CGFloat(y)
            polygon([roomPoint(a-0.5,b-0.5),roomPoint(a+0.5,b-0.5),roomPoint(a+0.5,b+0.5),roomPoint(a-0.5,b+0.5)],floor.withAlphaComponent((x+y)%2==0 ? 1:0.90),trim,-100)
        }}
        let lo:CGFloat = -0.5, hi:CGFloat = 5.5, h:CGFloat = 102
        polygon([roomPoint(lo,lo),roomPoint(hi,lo),roomPoint(hi,lo,h),roomPoint(lo,lo,h)],wall,trim,-90)
        polygon([roomPoint(lo,lo),roomPoint(lo,hi),roomPoint(lo,hi,h),roomPoint(lo,lo,h)],wall.withAlphaComponent(0.82),trim,-89)
        polygon([roomPoint(lo,lo,h),roomPoint(hi,lo,h),roomPoint(hi,lo,h+5),roomPoint(lo,lo,h+5)],trim,trim,-88)
        polygon([roomPoint(lo,lo,h),roomPoint(lo,hi,h),roomPoint(lo,hi,h+5),roomPoint(lo,lo,h+5)],trim,trim,-88)
        polygon([roomPoint(1.5,5.5),roomPoint(2.5,5.5),roomPoint(2.5,6.05),roomPoint(1.5,6.05)],gold,trim,-80)
        let arrow=SKLabelNode(fontNamed:"Menlo-Bold");arrow.text="↓";arrow.fontColor=cream;arrow.fontSize=22;arrow.verticalAlignmentMode = .center;arrow.position=roomPoint(2,5.83);arrow.zPosition = -79;world.addChild(arrow)
    }
    private func doorHit(_ point:CGPoint)->Int?{
        // Same scaled floorplan coordinate as the generated shell: 5/12 across.
        for (id,left) in [(1,0.52),(2,6.52)] {
            let x=left+2.96*2.5/6.0
            let base=roomPoint(CGFloat(x),3.48)
            let dx=point.x-base.x, dy=point.y-(base.y-dx*0.5)
            if abs(dx)<=40 && dy >= -8 && dy<=118{return id}
        }
        return nil
    }
    private func startPortal(_ id:Int){
        pending=nil;portal=nil;targetMark?.removeFromParent()
        let ok=id==0 ? town_approach_exit():town_approach_door(Int32(id))
        if ok != 0 {portal=id}
    }
    private func finishPortal(_ id:Int){
        portal=nil
        let ok=id==0 ? town_exit():town_enter(Int32(id))
        guard ok != 0 else{return}
        saveLocation();renderWorld()
        world.removeAllActions();world.alpha=0.0;world.run(.fadeIn(withDuration:0.18))
    }
    private func makeActor(_ name:String)->SKSpriteNode {let n=SKSpriteNode(texture:texture(name),size:CGSize(width:64,height:86));n.anchorPoint=CGPoint(x:0.5,y:4.0/86.0);world.addChild(n);return n}
    private func fit(){
        if let id=talking,let npc=npcs[id] {
            let a=actor.position,b=npc.position
            let w=abs(a.x-b.x)+250,h=abs(a.y-b.y)+235
            eye.removeAllActions()
            eye.setScale(max(1,max(w/max(size.width,1),h/max(size.height,1))))
            eye.position=CGPoint(x:(a.x+b.x)/2,y:(a.y+b.y)/2+83)
        }else{
            eye.setScale(town_room()==0 ? max(1.15,850/max(size.width,1)):max(1.0,580/max(size.width,1)))
        }
    }
    override func didChangeSize(_ oldSize:CGSize){super.didChangeSize(oldSize);if didStart{fit();reflowSpeech()}}
    func center(){eye.removeAllActions();eye.run(.move(to:CGPoint(x:actor.position.x*0.45,y:actor.position.y*0.35-130),duration:0.28))}
    private func speechLabel(_ text:String,width:CGFloat)->SKLabelNode{
        let label=SKLabelNode(fontNamed:"HelveticaNeue-Medium")
        label.text=text;label.fontSize=16;label.fontColor=charcoal
        label.numberOfLines=0;label.preferredMaxLayoutWidth=width;label.lineBreakMode = .byCharWrapping
        label.horizontalAlignmentMode = .center;label.verticalAlignmentMode = .center
        return label
    }
    func speech(_ id:Int?, _ message:String){
        if let id=id,npcs[id]==nil{return}
        clearSpeech();speechText=message;speechResident=id
        reflowSpeech()
    }
    private var bubbleWidth:CGFloat{max(32,min(300,size.width-20))}
    private var bubbleTextHeight:CGFloat{max(20,min(180,size.height-66))}
    private func reflowSpeech(){
        guard !speechText.isEmpty else{return}
        let offset=speechParts.prefix(speechIndex).reduce(0){$0+$1.count}
        let width=max(12,bubbleWidth-24),limit=bubbleTextHeight
        speechParts=SpeechPages.split(speechText){[weak self] page in
            guard let self=self else{return false}
            let label=self.speechLabel(page,width:width)
            return label.frame.height<=limit && label.frame.width<=width+1
        }
        var consumed=0;speechIndex=0
        for (i,page) in speechParts.enumerated(){
            speechIndex=i
            if offset<consumed+page.count{break}
            consumed+=page.count
        }
        drawSpeechPage()
    }
    private func drawSpeechPage(){
        speechBubble?.removeFromParent();speechBubble=nil
        guard speechParts.indices.contains(speechIndex) else{return}
        let anchor:SKSpriteNode
        if let id=speechResident{guard let n=npcs[id] else{return};anchor=n}else{anchor=actor}
        let width=bubbleWidth,label=speechLabel(speechParts[speechIndex],width:max(12,bubbleWidth-24))
        let paged=speechParts.count>1
        let height=max(34,label.frame.height+16+(paged ? 17:0))
        let bubble=SKShapeNode(rectOf:CGSize(width:width,height:height),cornerRadius:12)
        bubble.name="speech";bubble.fillColor=cream;bubble.strokeColor=gold;bubble.lineWidth=2
        bubble.zPosition=10000;label.zPosition=1;label.position.y=paged ? 7:0;bubble.addChild(label)
        if paged{
            let page=SKLabelNode(fontNamed:"HelveticaNeue-Medium")
            page.fontSize=10;page.fontColor=charcoal
            page.text="\(speechIndex+1)/\(speechParts.count)"+(speechIndex+1<speechParts.count ? " · Tap for more":" · End")
            page.verticalAlignmentMode = .center;page.position.y = -height/2+11;page.zPosition=1;bubble.addChild(page)
        }
        let head=eye.convert(CGPoint(x:anchor.position.x,y:anchor.position.y+94),from:world)
        let xLimit=max(0,(size.width-width)/2-7),yLimit=max(0,(size.height-height)/2-10)
        bubble.position=CGPoint(x:max(-xLimit,min(xLimit,head.x)),y:max(-yLimit,min(yLimit,head.y+height/2+10)))
        let tail=CGMutablePath();tail.move(to:CGPoint(x:-7,y:-height/2));tail.addLine(to:CGPoint(x:0,y:-height/2-7));tail.addLine(to:CGPoint(x:7,y:-height/2));tail.closeSubpath()
        let tip=SKShapeNode(path:tail);tip.fillColor=cream;tip.strokeColor=gold;tip.lineWidth=1;bubble.addChild(tip)
        eye.addChild(bubble);speechBubble=bubble
    }
    private func clearSpeech(){
        speechBubble?.removeFromParent();speechBubble=nil
        speechText="";speechResident=nil;speechParts.removeAll();speechIndex=0
        actor.childNode(withName:"speech")?.removeFromParent()
        for node in npcs.values {node.childNode(withName:"speech")?.removeFromParent()}
    }
    func closeDialogue(){talking=nil;clearSpeech();fit()
        if town_room() != 0 {eye.position=CGPoint(x:0,y:-70)}
        onStatus?("Tap a street tile to walk · Tap a resident to talk")}
    func approach(_ id:Int){
        guard didStart,residents.indices.contains(id),town_npc_visible(Int32(id)) != 0 else{return};portal=nil;talking=nil;targetMark?.removeFromParent();pending=id
        if town_approach(Int32(id))==0 {pending=nil;onStatus?("No route to that resident");return}
        if town_near(Int32(id)) != 0 {open(id)} else {onStatus?("Walking to \(residents[id].name)…")}
    }
    private func open(_ id:Int){pending=nil;talking=id;targetMark?.removeFromParent();fit();onDialogue?(id)}
    override func touchesEnded(_ touches:Set<UITouch>,with event:UIEvent?){
        guard didStart,let touch=touches.first else{return}
        if talking != nil {
            if let bubble=speechBubble,bubble.contains(touch.location(in:eye)),speechIndex+1<speechParts.count{
                speechIndex+=1;drawSpeechPage()
            }
            return
        }
        let point=touch.location(in:world)
        for (id,node) in npcs.sorted(by:{$0.value.zPosition>$1.value.zPosition}) {if node.contains(point){approach(id);return}}
        if town_room()==0,let door=doorHit(point){startPortal(door);return}
        let xf=point.x/44, yf = -point.y/22
        let rx=(xf+yf)/2,ry=(yf-xf)/2
        if town_room() != 0 && rx>=1.4 && rx<=2.6 && ry>=5.35 && ry<=6.2 {startPortal(0);return}
        let x=Int32(rx.rounded()),y=Int32(ry.rounded());pending=nil;portal=nil
        targetMark?.removeFromParent(); if town_target(x,y)==0{onStatus?("That tile is blocked");return}
        let mark=SKShapeNode(ellipseOf:CGSize(width:43,height:20));mark.strokeColor=cream;mark.fillColor=gold.withAlphaComponent(0.18);mark.lineWidth=2;mark.position=p(x,y);mark.zPosition=CGFloat(x+y)*10+1;world.addChild(mark);targetMark=mark;onStatus?("Exploring Main Avenue")
    }
    override func update(_ currentTime:TimeInterval){
        guard didStart else{return};let dt=last==0 ? 0 : min(0.1,max(0,currentTime-last));last=currentTime
        guard talking==nil else{return};motion+=dt;patrol+=dt
        if motion>=0.20 {motion=0
            let stepped=town_step()
            if stepped != 0 {place(actor,town_x(),town_y(),animate:true);saveLocation()}
            if stepped==0 && town_has_path()==0,let id=portal {finishPortal(id);return}
            if town_has_path()==0 {targetMark?.removeFromParent();if let id=pending {if town_near(Int32(id)) != 0{open(id)}else{pending=nil;onStatus?("Resident moved. Tap to approach again.")}}}
        }
        if patrol>=2.1 {patrol=0;for (i,node) in npcs where pending != i {if town_tick_npc(Int32(i)) != 0{place(node,town_npc_x(Int32(i)),town_npc_y(Int32(i)),animate:true)}}}
        if town_room()==0 && !eye.hasActions(){let goal=CGPoint(x:actor.position.x*0.42,y:actor.position.y*0.25-105);let f=CGFloat(min(1,dt*2.3));eye.position=CGPoint(x:eye.position.x+(goal.x-eye.position.x)*f,y:eye.position.y+(goal.y-eye.position.y)*f)}
    }
}

final class TownController:UIViewController,UITextFieldDelegate {
    private let sk=SKView(),scene=TownScene()
    private let panel=UIStackView(),speaker=UILabel(),input=UITextField(),history=UITextView(),status=UILabel()
    private let xeno=GuffXeno(),link=GuffLinkSettings.shared,chat=GuffChatStore()
    private let mind=GuffMindStore()
    private var useNeural=true // on-device only; no paid or cloud inference
    private var useRemote=false // explicit per-session selection; default is local
    private var selected:Int?,transientTurn:GuffTurn?,requestTask:Task<Void,Never>?
    private var fullBottom:NSLayoutConstraint!,chatBottom:NSLayoutConstraint!
    private var sendButton:UIButton!
    private func button(_ title:String,_ action:Selector)->UIButton{
        let b=UIButton(type:.system);b.setTitle(title,for:.normal);b.tintColor=cream
        b.titleLabel?.font = .systemFont(ofSize:14,weight:.semibold)
        b.addTarget(self,action:action,for:.touchUpInside);return b
    }
    override func viewDidLoad(){
        super.viewDidLoad();view.backgroundColor=charcoal
        sk.translatesAutoresizingMaskIntoConstraints=false;view.addSubview(sk)
        fullBottom=sk.bottomAnchor.constraint(equalTo:view.bottomAnchor)
        NSLayoutConstraint.activate([sk.topAnchor.constraint(equalTo:view.topAnchor),fullBottom,sk.leadingAnchor.constraint(equalTo:view.leadingAnchor),sk.trailingAnchor.constraint(equalTo:view.trailingAnchor)])
        let hold=UILongPressGestureRecognizer(target:self,action:#selector(returnToTitle(_:)));hold.minimumPressDuration=0.8;hold.cancelsTouchesInView=true;sk.addGestureRecognizer(hold)
        sk.accessibilityCustomActions=[UIAccessibilityCustomAction(name:"Return to title",target:self,selector:#selector(accessibleMenu))]
        speaker.font = .systemFont(ofSize:14,weight:.semibold);speaker.textColor=cream
        let header=UIStackView(arrangedSubviews:[speaker,button("Engine",#selector(configureEngine)),button("History",#selector(toggleHistory)),button("Close",#selector(dismissDialogue))]);header.axis = .horizontal;header.spacing=10
        speaker.setContentHuggingPriority(.defaultLow,for:.horizontal)
        history.font = .systemFont(ofSize:14);history.textColor=cream;history.backgroundColor=charcoal;history.layer.cornerRadius=8;history.isEditable=false;history.isSelectable=true;history.dataDetectorTypes = [.link]
        history.heightAnchor.constraint(equalToConstant:155).isActive=true;history.isHidden=true
        status.font = .systemFont(ofSize:10);status.textColor=cream;status.numberOfLines=2
        input.font = .systemFont(ofSize:16);input.textColor=charcoal;input.backgroundColor=cream;input.borderStyle = .roundedRect
        input.attributedPlaceholder=NSAttributedString(string:"Say something…",attributes:[.foregroundColor:charcoal.withAlphaComponent(0.6)])
        input.returnKeyType = .send;input.delegate=self;input.autocapitalizationType = .sentences
        sendButton=button("Send",#selector(sendMessage))
        let compose=UIStackView(arrangedSubviews:[input,sendButton]);compose.axis = .horizontal;compose.spacing=10;compose.distribution = .fill
        input.setContentHuggingPriority(.defaultLow,for:.horizontal);sendButton.setContentHuggingPriority(.required,for:.horizontal);sendButton.setContentCompressionResistancePriority(.required,for:.horizontal)
        panel.axis = .vertical;panel.spacing=5;panel.backgroundColor=forest;panel.layer.cornerRadius=12;panel.layer.borderWidth=1;panel.layer.borderColor=gold.cgColor
        panel.isLayoutMarginsRelativeArrangement=true;panel.layoutMargins=UIEdgeInsets(top:6,left:10,bottom:6,right:10)
        let views:[UIView] = [header,history,button("Copy Sesh Log",#selector(copySeshLog)),status,compose];for v in views{panel.addArrangedSubview(v)}
        panel.translatesAutoresizingMaskIntoConstraints=false;panel.isHidden=true;view.addSubview(panel)
        let safe=view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([panel.leadingAnchor.constraint(equalTo:safe.leadingAnchor,constant:8),panel.trailingAnchor.constraint(equalTo:safe.trailingAnchor,constant:-8),panel.bottomAnchor.constraint(equalTo:view.keyboardLayoutGuide.topAnchor,constant:-6),input.heightAnchor.constraint(greaterThanOrEqualToConstant:36)])
        chatBottom=sk.bottomAnchor.constraint(equalTo:panel.topAnchor,constant:-4)
        scene.scaleMode = .resizeFill;scene.onDialogue={[weak self] in self?.show($0)};sk.preferredFramesPerSecond=60;sk.ignoresSiblingOrder=true;sk.presentScene(scene)
    }
    private var worldID:Int{MemoryStore.shared.book.current?.id ?? 0}
    private var mode:String {
        if useRemote && link.config != nil{return "Ready · Connected model"}
        return useNeural && GuffOnDevice.available ? "Ready" : "Ready · Limited dialogue"
    }
    private func refreshHistory(){
        guard let id=selected else{return}
        var rows=chat.history(world:worldID).filter{$0.resident==residents[id].name}
        if let turn=transientTurn,turn.resident==residents[id].name{rows.append(turn)}
        history.text=rows.isEmpty ? "No messages yet." : rows.map{"ETHER: \($0.question)\n\($0.resident): \($0.answer)"}.joined(separator:"\n\n")
        if !history.text.isEmpty{history.scrollRangeToVisible(NSRange(location:(history.text as NSString).length-1,length:1))}
    }
    private func show(_ id:Int){
        selected=id;transientTurn=nil;speaker.text=residents[id].name;status.text=mode
        panel.isHidden=false;history.isHidden=true;input.text=""
        fullBottom.isActive=false;chatBottom.isActive=true
        _ = MemoryStore.shared.encounter(residents[id].name)
        refreshHistory();scene.speech(id,"Hey, Ether.")
        input.becomeFirstResponder()
    }
    @objc private func copySeshLog(){
        guard let id=selected else{return}
        let name=residents[id].name
        guard let log=SeshLog.render(world:worldID,resident:name,rows:chat.history(world:worldID),pending:transientTurn) else {
            status.text="No \(name) messages to copy yet.";return
        }
        UIPasteboard.general.setItems([["public.utf8-plain-text":log]],options:[.localOnly:true])
        status.text="Copied \(name) history · Dev Log \(SeshLog.number)"
        UIAccessibility.post(notification:.announcement,argument:status.text)
    }
    @objc private func toggleHistory(){
        history.isHidden.toggle()
        if !history.isHidden{input.resignFirstResponder()}
        refreshHistory()
    }
    func textFieldDidBeginEditing(_ textField:UITextField){history.isHidden=true}
    @objc private func configureEngine(){
        guard requestTask==nil else{return}
        input.resignFirstResponder()
        let ready=GuffOnDevice.available
        let availability=ready ? "Neural backend: Apple Foundation Models, available." : "Neural backend unavailable. Apple Intelligence and iOS 26+ are required for hybrid mode."
        let dialog=UIAlertController(title:"XENO engine",message:"\(availability) Hybrid mode uses XENO and the local neural backend. Explicit research sends the requested public query to Wikipedia, Crossref scholarly metadata, Hugging Face model search or checks known public GitHub repositories; private notes, resident memory and chat history are not sent to those sources. Model Link is optional and does not receive resident memory. No voice input.",preferredStyle:.alert)
        dialog.addAction(UIAlertAction(title:"XENO · Hybrid",style:.default){[weak self] _ in
            guard let self=self else{return}
            self.useRemote=false;self.useNeural=true;self.status.text=self.mode
        })
        dialog.addAction(UIAlertAction(title:"XENO · Local rules only",style:.default){[weak self] _ in
            guard let self=self else{return}
            self.useRemote=false;self.useNeural=false;self.status.text=self.mode
        })
        dialog.addAction(UIAlertAction(title:"Configure optional model",style:.default){[weak self] _ in self?.configureLink()})
        dialog.addAction(UIAlertAction(title:"Cancel",style:.cancel))
        present(dialog,animated:true)
    }
    private func configureLink(){
        guard requestTask==nil else{return}
        input.resignFirstResponder()
        let dialog=UIAlertController(title:"Model connection",message:"Optional HTTPS chat-completions endpoint. Sending shares your message, recent external-model turns with this NPC, room name and public repository catalog with the configured host. Private notes stay local. A model server is required; this is not a direct GUFF L28 kernel connection.",preferredStyle:.alert)
        dialog.addTextField{field in field.placeholder="https://host/v1/chat/completions";field.text=self.link.config?.endpoint.absoluteString;field.keyboardType = .URL;field.autocapitalizationType = .none;field.autocorrectionType = .no}
        dialog.addTextField{field in field.placeholder="Model identifier";field.text=self.link.config?.model;field.autocapitalizationType = .none;field.autocorrectionType = .no}
        dialog.addTextField{field in field.placeholder="Bearer token (optional; re-enter)";field.isSecureTextEntry=true;field.autocapitalizationType = .none;field.autocorrectionType = .no}
        dialog.addAction(UIAlertAction(title:"Cancel",style:.cancel))
        dialog.addAction(UIAlertAction(title:"Use XENO locally",style:.default){[weak self] _ in
            guard let self=self else{return}
            do{try self.link.disable();self.useRemote=false;self.useNeural=true;self.status.text=self.mode}catch{self.status.text=error.localizedDescription}
        })
        dialog.addAction(UIAlertAction(title:"Connect",style:.default){[weak self,weak dialog] _ in
            guard let self=self,let fields=dialog?.textFields,fields.count==3 else{return}
            guard let c=GuffLinkConfig(endpoint:fields[0].text ?? "",model:fields[1].text ?? "") else{self.status.text="Invalid HTTPS endpoint or model.";return}
            do{try self.link.save(c,token:fields[2].text ?? "");self.useRemote=true;self.status.text="MODEL LINK · Configured; send to test"}
            catch{self.status.text=error.localizedDescription}
        })
        present(dialog,animated:true)
    }
    private func complete(_ id:Int,_ world:Int,_ question:String,_ answer:String,_ source:String){
        guard selected==id,worldID==world else{return}
        let turn=GuffTurn(resident:residents[id].name,question:question,answer:answer,provider:source,entryID:UUID().uuidString,recordedAt:ISO8601DateFormatter().string(from:Date()),recordedBuild:SeshLog.build)
        let saved=chat.append(world:world,turn:turn);transientTurn=saved ? nil:turn
        let memorySaved=mind.observe(world:world,turn:turn)
        status.text = !saved ? "Reply not saved" : !memorySaved ? "Resident memory unavailable or full" : "Tap speech bubble to continue long replies"
        scene.speech(id,answer);refreshHistory()
    }
    @objc private func sendMessage(){
        guard requestTask==nil,let id=selected,let raw=input.text else{return}
        let text=raw.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !text.isEmpty else{return}
        guard text.utf8.count<=2048 else{status.text="Message exceeds 2,048 bytes.";return}
        let book=MemoryStore.shared.book,world=worldID,name=residents[id].name
        let history=chat.history(world:world)
        let memoryReady=mind.prepare(world:world,legacy:history)
        let snapshot=memoryReady ? mind.snapshot(world:world,resident:name,query:text):nil
        let ctx=GuffContext(room:Int(town_room()),x:Int(town_x()),y:Int(town_y()),visits:book.current?.visits ?? 0,notes:Array(book.notes.suffix(200)).map{$0.text},recent:history,lighting:scene.lightingName,residentObjective:snapshot?.goal,residentMemory:snapshot?.context ?? [])
        input.text="";scene.speech(nil,text)
        if let command=GuffMindStore.command(text){
            let result=mind.execute(world:world,resident:name,command:command)
            complete(id,world,text,result.0,result.1 ? "MIND · Local":"MIND · Failed")
            if !result.1{status.text="Resident memory action failed"}
            return
        }
        if let preview=GuffGrounding.preview(text){
            GuffOnDevice.reset(world:world,resident:name)
            let applied=scene.previewLighting(preview)
            complete(id,world,text,applied ? (preview == .original ? "Original lighting restored." : "I've applied a temporary \(preview.rawValue) lighting preview. Say restore original lighting to undo it.") : "I couldn't apply the lighting preview.",applied ? "WORK · World preview":"WORK · World preview failed")
            return
        }
        let action=GuffResonance.action(text)
        switch action {
        case .saveNote(let note):
            GuffOnDevice.reset(world:world,resident:name)
            let saved=MemoryStore.shared.addNote(note)
            complete(id,world,text,saved ? "Saved that to our archive. It remains a note, not approved canon." : "I couldn't save that note. Check the archive limit and note length (500 characters).",saved ? "WORK · Archive":"WORK · Archive failed")
            return
        case .research(let topic):
            let plan:ResearchPlan
            do{plan=try ResearchPlan.resolve(topic,context:ctx)}catch{
                complete(id,world,text,error.localizedDescription,"WORK · Research failed");return
            }
            let localSynthesis=useNeural && !useRemote && GuffOnDevice.available
            status.text="Researching…";sendButton.isEnabled=false
            requestTask=Task{[weak self] in
                do{
                    let bundle=try await GuffResearch.investigate(plan)
                    try Task.checkCancellation()
                    let synthesis=localSynthesis ? try await GuffOnDevice.synthesizeResearch(bundle,resident:name) : nil
                    try Task.checkCancellation()
                    guard let self=self,self.selected==id,self.worldID==world else{return}
                    self.complete(id,world,text,bundle.report(synthesis:synthesis),"WORK · Research")
                    self.history.isHidden=false;self.input.resignFirstResponder();self.refreshHistory()
                    if self.status.text != "Resident memory unavailable or full" && self.status.text != "Reply not saved"{self.status.text="Research sources in History"}
                    self.requestTask=nil;self.sendButton.isEnabled=true
                }catch{
                    guard !Task.isCancelled,let self=self,self.selected==id,self.worldID==world else{return}
                    self.complete(id,world,text,"I couldn't verify a relevant source. "+error.localizedDescription,"WORK · Research failed")
                    if self.status.text != "Resident memory unavailable or full" && self.status.text != "Reply not saved"{self.status.text="Research failed"}
                    self.requestTask=nil;self.sendButton.isEnabled=true
                }
            }
            return
        case .repository,.modelSearch:
            GuffOnDevice.reset(world:world,resident:name)
            status.text="Researching…";sendButton.isEnabled=false
            requestTask=Task{[weak self] in
                do{
                    let receipt=try await GuffResearch.run(action)
                    try Task.checkCancellation()
                    guard let self=self,self.selected==id,self.worldID==world else{return}
                    self.complete(id,world,text,receipt.reply,"WORK · Research")
                    self.history.isHidden=false;self.input.resignFirstResponder();self.refreshHistory()
                    if self.status.text != "Resident memory unavailable or full" && self.status.text != "Reply not saved"{self.status.text="Research complete · Source in History"}
                    self.requestTask=nil;self.sendButton.isEnabled=true
                }catch{
                    guard !Task.isCancelled,let self=self,self.selected==id,self.worldID==world else{return}
                    self.complete(id,world,text,"I couldn't retrieve that source. "+error.localizedDescription,"WORK · Research failed")
                    if self.status.text != "Resident memory unavailable or full" && self.status.text != "Reply not saved"{self.status.text="Research failed"}
                    self.requestTask=nil;self.sendButton.isEnabled=true
                }
            }
            return
        case .chat:break
        }
        if let report=GuffCortex.devReply(resident:name,message:text,context:ctx,engine:mode,storageReady:memoryReady){
            complete(id,world,text,report,"DEV · 001");return
        }
        if let report=GuffCortex.direct(resident:name,message:text,context:ctx){
            complete(id,world,text,report,"CORTEX · Report");return
        }
        if let social=GuffSocial.reply(name,text,ctx){
            complete(id,world,text,social,"GUFF · Social");return
        }
        let banter=GuffBanter.kind(text)
        if banter==nil,let direct=GuffResonance.immediate(resident:name,message:text,context:ctx){
            complete(id,world,text,direct,"XENO · Dialogue")
            return
        }
        if useRemote,let config=link.config {
            let token:String
            do{token=try link.token()}catch{input.text=text;status.text=error.localizedDescription;return}
            status.text="Thinking…";sendButton.isEnabled=false
            requestTask=Task{[weak self] in
                do{
                    let answer=try await GuffModelLink.respond(config:config,token:token,resident:name,message:text,context:ctx)
                    try Task.checkCancellation()
                    guard let self=self,self.selected==id,self.worldID==world else{return}
                    let frame=GuffGrounding.frame(resident:name,message:text,context:ctx)
                    guard GuffCortex.validReply(answer),GuffCortex.rejection(answer,frame:frame,context:ctx)==nil else{throw GuffOnDeviceError.invalidOutput}
                    self.complete(id,world,text,answer,"MODEL LINK")
                    self.requestTask=nil;self.sendButton.isEnabled=true
                }catch{
                    guard !Task.isCancelled,let self=self,self.selected==id,self.worldID==world else{return}
                    self.status.text="MODEL LINK · "+error.localizedDescription
                    if self.input.text?.isEmpty==true{self.input.text=text}
                    self.requestTask=nil;self.sendButton.isEnabled=true
                }
            }
        }else{
            let program=xeno.program(text)
            let ready=useNeural && GuffOnDevice.available
            // Deterministic fast path for greetings, identity, acknowledgement and status.
            let direct:[XenoIntent]=[.greeting,.gratitude,.acknowledgement,.social,.identity]
            if program.intent == .status {
                let answer=ready ? "Conversation is available, and I can look up public sources when you ask. What should we test next?" : "I can look up public sources when you ask. Open-ended dialogue is limited right now."
                complete(id,world,text,answer,"XENO · Status");return
            }
            if ready && (banter != nil || !direct.contains(program.intent)) {
                status.text="Thinking…";sendButton.isEnabled=false
                requestTask=Task{[weak self] in
                    do{
                        let answer=try await GuffOnDevice.respond(world:world,resident:name,message:text,context:ctx)
                        try Task.checkCancellation()
                        guard let self=self,self.selected==id,self.worldID==world else{return}
                        self.complete(id,world,text,answer,"CORTEX · Neural")
                        self.requestTask=nil;self.sendButton.isEnabled=true
                    }catch{
                        guard !Task.isCancelled,let self=self,self.selected==id,self.worldID==world else{return}
                        let frame=GuffGrounding.frame(resident:name,message:text,context:ctx)
                        let fallback=banter.map{GuffBanter.fallback(resident:name,kind:$0,context:ctx)} ?? GuffGrounding.fallback(frame:frame,context:ctx,neuralReady:GuffOnDevice.available)
                        self.complete(id,world,text,fallback,banter != nil ? "BANTER · Local":"XENO · Rule fallback")
                        if self.status.text != "Resident memory unavailable or full" && self.status.text != "Reply not saved"{self.status.text="Limited reply"}
                        self.requestTask=nil;self.sendButton.isEnabled=true
                    }
                }
            }else{
                let frame=GuffGrounding.frame(resident:name,message:text,context:ctx)
                let reply=banter.map{GuffBanter.fallback(resident:name,kind:$0,context:ctx)} ?? GuffGrounding.fallback(frame:frame,context:ctx,neuralReady:ready)
                complete(id,world,text,reply,banter != nil ? "BANTER · Local":"XENO · Grounded rules")
            }
        }
    }
    func textFieldShouldReturn(_ textField:UITextField)->Bool{sendMessage();return false}
    private func cancelRequest(){requestTask?.cancel();requestTask=nil;sendButton.isEnabled=true}
    @objc private func dismissDialogue(){
        cancelRequest();input.resignFirstResponder();panel.isHidden=true;selected=nil;transientTurn=nil
        chatBottom.isActive=false;fullBottom.isActive=true;scene.closeDialogue()
    }
    @objc private func returnToTitle(_ hold:UILongPressGestureRecognizer){if hold.state == .began {openMenu()}}
    @objc private func accessibleMenu()->Bool{openMenu();return true}
    @objc private func openMenu(){guard let window=view.window else{return};cancelRequest();input.resignFirstResponder();sk.presentScene(nil);window.rootViewController=StartController()}
    override var prefersStatusBarHidden:Bool{true}
    override var supportedInterfaceOrientations:UIInterfaceOrientationMask{.portrait}
}

final class StartController:UIViewController {
    private let memory = MemoryStore.shared
    private let summary = UILabel()
    private let resumeButton = UIButton(type:.system)
    private let newButton = UIButton(type:.system)
    private func titleLabel(_ text:String,_ size:CGFloat,_ bold:Bool=false)->UILabel {
        let l=UILabel();l.text=text;l.textColor=cream;l.font=serif(size,bold:bold);l.numberOfLines=0;l.textAlignment = .center;return l
    }
    private func configure(_ b:UIButton,_ title:String,_ action:Selector){
        var c=UIButton.Configuration.filled()
        c.title=title;c.baseBackgroundColor=forest;c.baseForegroundColor=cream
        c.contentInsets=NSDirectionalEdgeInsets(top:15,leading:12,bottom:15,trailing:12)
        c.cornerStyle = .small
        b.configuration=c;b.layer.borderColor=gold.cgColor;b.layer.borderWidth=1;b.layer.cornerRadius=7
        b.addTarget(self,action:action,for:.touchUpInside)
    }
    override func viewDidLoad(){
        super.viewDidLoad();view.backgroundColor=charcoal
        let safe=view.safeAreaLayoutGuide
        let scroll=UIScrollView();scroll.translatesAutoresizingMaskIntoConstraints=false;view.addSubview(scroll)
        let stack=UIStackView();stack.axis = .vertical;stack.spacing=12;stack.translatesAutoresizingMaskIntoConstraints=false;scroll.addSubview(stack)
        NSLayoutConstraint.activate([scroll.topAnchor.constraint(equalTo:safe.topAnchor),scroll.bottomAnchor.constraint(equalTo:safe.bottomAnchor),scroll.leadingAnchor.constraint(equalTo:safe.leadingAnchor),scroll.trailingAnchor.constraint(equalTo:safe.trailingAnchor),stack.topAnchor.constraint(equalTo:scroll.contentLayoutGuide.topAnchor,constant:24),stack.bottomAnchor.constraint(equalTo:scroll.contentLayoutGuide.bottomAnchor,constant:-24),stack.leadingAnchor.constraint(equalTo:scroll.contentLayoutGuide.leadingAnchor,constant:24),stack.trailingAnchor.constraint(equalTo:scroll.contentLayoutGuide.trailingAnchor,constant:-24),stack.widthAnchor.constraint(equalTo:scroll.frameLayoutGuide.widthAnchor,constant:-48)])
        stack.addArrangedSubview(titleLabel("ETHERTECH PRESENTS",11,true))
        stack.addArrangedSubview(titleLabel("DEFACTO\n32",38,true))
        stack.addArrangedSubview(titleLabel("v1.0.1 · DEV LOG 001",12,true))
        let art=UIImageView(image:UIImage(named:"preview.jpg"));art.contentMode = .scaleAspectFit;art.clipsToBounds=true
        art.layer.cornerRadius=8;art.backgroundColor=forest;art.layer.borderWidth=1;art.layer.borderColor=gold.cgColor
        art.heightAnchor.constraint(equalToConstant:205).isActive=true;stack.addArrangedSubview(art)
        configure(resumeButton,"Continue",#selector(resumeWorld));configure(newButton,"New World",#selector(createWorld))
        let archive=UIButton(type:.system);configure(archive,"SAELIS · Memory Archive",#selector(showArchive))
        stack.addArrangedSubview(resumeButton);stack.addArrangedSubview(newButton);stack.addArrangedSubview(archive)
        summary.font=serif(13);summary.textColor=cream;summary.numberOfLines=0;summary.textAlignment = .center
        stack.addArrangedSubview(summary)
        stack.addArrangedSubview(titleLabel("LOCAL WORLD · PRIVATE SAVE\nSpiralOS · Persistent resident intelligence",11))
        refresh()
    }
    override func viewWillAppear(_ animated:Bool){super.viewWillAppear(animated);refresh()}
    private func refresh(){
        resumeButton.isEnabled=memory.book.current != nil && memory.problem == nil
        newButton.isEnabled=memory.problem == nil
        resumeButton.alpha=resumeButton.isEnabled ? 1 : 0.45
        newButton.alpha=newButton.isEnabled ? 1 : 0.45
        if let error=memory.problem {summary.text=error}
        else if let world=memory.book.current {summary.text="World \(world.id) · \(world.visits) conversations\n\(memory.book.notes.count) private notes · \(memory.book.archived.count) archived worlds"}
        else {summary.text="Your town is waiting. Start a new world."}
    }
    private func enter(){guard memory.book.current != nil,memory.problem == nil,let window=view.window else{return};window.rootViewController=TownController()}
    @objc private func resumeWorld(){enter()}
    @objc private func createWorld(){
        if memory.book.current == nil {beginNew();return}
        let dialog=UIAlertController(title:"Start a new world?",message:"Your existing world will be archived, not deleted. Your private notes will remain available.",preferredStyle:.alert)
        dialog.addAction(UIAlertAction(title:"Cancel",style:.cancel))
        dialog.addAction(UIAlertAction(title:"Archive & Start",style:.default){[weak self] _ in self?.beginNew()})
        present(dialog,animated:true)
    }
    private func beginNew(){
        if memory.newWorld(){enter()}else{summary.text=memory.problem ?? "Could not start a world. Archive limit: 20 saved worlds. Existing data retained."}
    }
    @objc private func showArchive(){
        let nav=UINavigationController(rootViewController:MemoryArchiveController())
        nav.modalPresentationStyle = .formSheet
        present(nav,animated:true)
    }
    override var prefersStatusBarHidden:Bool{true}
    override var supportedInterfaceOrientations:UIInterfaceOrientationMask{.portrait}
}

final class MemoryArchiveController:UIViewController {
    private let memory=MemoryStore.shared
    private let page=UITextView()
    private let formatter:DateFormatter = {
        let f=DateFormatter();f.dateStyle = .medium;f.timeStyle = .short;return f
    }()
    override func viewDidLoad(){
        super.viewDidLoad();title="SAELIS Archive";view.backgroundColor=charcoal
        navigationController?.navigationBar.tintColor=cream
        navigationController?.navigationBar.barStyle = .black
        navigationItem.leftBarButtonItem=UIBarButtonItem(barButtonSystemItem:.done,target:self,action:#selector(finish))
        let add=UIBarButtonItem(title:"Add Note",style:.plain,target:self,action:#selector(addNote))
        add.isEnabled=memory.problem == nil;navigationItem.rightBarButtonItem=add
        page.translatesAutoresizingMaskIntoConstraints=false;page.backgroundColor=charcoal;page.textColor=cream;page.font=serif(15);page.isEditable=false
        page.textContainerInset=UIEdgeInsets(top:18,left:15,bottom:18,right:15);view.addSubview(page)
        let safe=view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([page.topAnchor.constraint(equalTo:safe.topAnchor),page.bottomAnchor.constraint(equalTo:safe.bottomAnchor),page.leadingAnchor.constraint(equalTo:safe.leadingAnchor),page.trailingAnchor.constraint(equalTo:safe.trailingAnchor)])
        render()
    }
    private func describe(_ w:WorldSave)->String {
        let roomName = w.room == 1 ? "EtherTech" : w.room == 2 ? "SafeHouse" : "Town"
        return "World \(w.id) · \(formatter.string(from:w.created))\nPosition: \(roomName) · \(w.x), \(w.y) · \(w.visits) encounters"
    }
    private func render(_ message:String?=nil){
        var lines=["PRIVATE LOCAL MEMORY","Stored on this device. Not connected to ChatGPT, an AI model, or external automation.",""]
        if let error=memory.problem{lines += [error,""]}
        if let message=message{lines += [message,""]}
        lines.append("CURRENT WORLD")
        if let world=memory.book.current {
            lines.append(describe(world));lines.append("Recent encounters (up to 100):")
            if world.encounters.isEmpty{lines.append("None recorded.")}
            for event in world.encounters.reversed(){lines.append("\(event.resident) · \(formatter.string(from:event.date))")}
        }else{lines.append("No current world.")}
        lines += ["","PROJECT NOTES · \(memory.book.notes.count)/200"]
        if memory.book.notes.isEmpty{lines.append("No notes yet. Tap Add Note.")}
        for note in memory.book.notes.reversed(){lines += [formatter.string(from:note.date),note.text,""]}
        lines += ["","ARCHIVED WORLDS · \(memory.book.archived.count)/20"]
        if memory.book.archived.isEmpty{lines.append("No previous worlds.")}
        for w in memory.book.archived.reversed(){lines.append(describe(w));for e in w.encounters.reversed(){lines.append("  \(e.resident) · \(formatter.string(from:e.date))")};lines.append("")}
        page.text=lines.joined(separator:"\n")
        page.setContentOffset(.zero,animated:false)
    }
    @objc private func addNote(){
        let dialog=UIAlertController(title:"New project note",message:"A private note, not a command to execute. Up to 500 characters.",preferredStyle:.alert)
        dialog.addTextField{$0.placeholder="Decision, idea, or reminder";$0.autocapitalizationType = .sentences}
        dialog.addAction(UIAlertAction(title:"Cancel",style:.cancel))
        dialog.addAction(UIAlertAction(title:"Save",style:.default){[weak self,weak dialog] _ in
            guard let self=self else{return}
            let note=dialog?.textFields?.first?.text ?? ""
            let ok=self.memory.addNote(note)
            self.render(ok ? "Note saved." : "Note not saved: empty, too long, archive full, or storage unavailable.")
        })
        present(dialog,animated:true)
    }
    @objc private func finish(){dismiss(animated:true)}
}

@main final class AppDelegate:UIResponder,UIApplicationDelegate {
    var window:UIWindow?
    func application(_ application:UIApplication,didFinishLaunchingWithOptions launchOptions:[UIApplication.LaunchOptionsKey:Any]?=nil)->Bool {
        let w=UIWindow(frame:UIScreen.main.bounds);w.rootViewController=StartController();w.makeKeyAndVisible();window=w;return true
    }
}
