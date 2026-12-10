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
    private var actor=SKSpriteNode(), npcs=[SKSpriteNode](), scenery=[SKSpriteNode]()
    private var last:TimeInterval=0, motion:TimeInterval=0, patrol:TimeInterval=0
    private var pending:Int?; private var talking:Int?; private var didStart=false
    private var targetMark:SKShapeNode?
    private var portal:Int? // 1 EtherTech, 2 SafeHouse, 0 exit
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
        world.removeAllChildren();npcs.removeAll();scenery.removeAll();targetMark=nil;pending=nil;portal=nil;talking=nil;motion=0;patrol=0
        if town_room()==0 {
            let map=SKSpriteNode(texture:texture("ground"),size:CGSize(width:1100,height:840));map.position=CGPoint(x:0,y:-145);map.zPosition = -100;world.addChild(map)
            if let url=Bundle.main.url(forResource:"scenery",withExtension:"json"),let data=try? Data(contentsOf:url),let items=try? JSONDecoder().decode([Scenery].self,from:data){
                for item in items {let t=texture(item.name);let n=SKSpriteNode(texture:t);n.size=t.size();n.position=CGPoint(x:CGFloat(item.x),y:CGFloat(item.y));n.zPosition=CGFloat(item.depth)*10;world.addChild(n);scenery.append(n)}
            }
            for i in residents.indices {let n=makeActor(residents[i].asset);place(n,town_npc_x(Int32(i)),town_npc_y(Int32(i)),animate:false);npcs.append(n)}
        } else {drawRoom()}
        actor=makeActor("director");place(actor,town_x(),town_y(),animate:false)
        fit();eye.removeAllActions()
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
    private func fit(){eye.setScale(town_room()==0 ? max(1.15,850/max(size.width,1)):max(1.0,580/max(size.width,1)))}
    override func didChangeSize(_ oldSize:CGSize){super.didChangeSize(oldSize);if didStart{fit()}}
    func center(){eye.removeAllActions();eye.run(.move(to:CGPoint(x:actor.position.x*0.45,y:actor.position.y*0.35-130),duration:0.28))}
    func closeDialogue(){talking=nil;onStatus?("Tap a street tile to walk · Tap a resident to talk")}
    func approach(_ id:Int){
        guard didStart,town_room()==0,residents.indices.contains(id) else{return};portal=nil;talking=nil;targetMark?.removeFromParent();pending=id
        if town_approach(Int32(id))==0 {pending=nil;onStatus?("No route to that resident");return}
        if town_near(Int32(id)) != 0 {open(id)} else {onStatus?("Walking to \(residents[id].name)…")}
    }
    private func open(_ id:Int){pending=nil;talking=id;targetMark?.removeFromParent();onDialogue?(id)}
    override func touchesEnded(_ touches:Set<UITouch>,with event:UIEvent?){
        guard didStart,talking==nil,let touch=touches.first else{return};let point=touch.location(in:world)
        for i in npcs.indices.sorted(by:{npcs[$0].zPosition>npcs[$1].zPosition}) {if npcs[i].contains(point){approach(i);return}}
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
        if patrol>=2.1 {patrol=0;for i in npcs.indices where pending != i {if town_tick_npc(Int32(i)) != 0{place(npcs[i],town_npc_x(Int32(i)),town_npc_y(Int32(i)),animate:true)}}}
        if town_room()==0 && !eye.hasActions(){let goal=CGPoint(x:actor.position.x*0.42,y:actor.position.y*0.25-105);let f=CGFloat(min(1,dt*2.3));eye.position=CGPoint(x:eye.position.x+(goal.x-eye.position.x)*f,y:eye.position.y+(goal.y-eye.position.y)*f)}
    }
}

final class TownController:UIViewController {
    private let sk=SKView(), scene=TownScene();private let status=UILabel(), count=UILabel(), speaker=UILabel(), dialogue=UILabel(), portrait=UIImageView(), panel=UIStackView(), nextButton=UIButton(type:.system), close=UIButton(type:.system)
    private var selected:Int?, line=0
    private func label(_ text:String,_ size:CGFloat,_ bold:Bool=false)->UILabel {let l=UILabel();l.text=text;l.font=serif(size,bold:bold);l.textColor=cream;l.numberOfLines=0;return l}
    private func button(_ name:String,_ action:Selector)->UIButton {let b=UIButton(type:.system);b.setTitle(name,for:.normal);b.titleLabel?.font=serif(15,bold:true);b.tintColor=cream;b.backgroundColor=forest;b.layer.borderWidth=1;b.layer.borderColor=gold.cgColor;b.layer.cornerRadius=6;b.contentEdgeInsets=UIEdgeInsets(top:11,left:11,bottom:11,right:11);b.addTarget(self,action:action,for:.touchUpInside);return b}
    private func row(_ views:[UIView])->UIStackView {let s=UIStackView(arrangedSubviews:views);s.axis = .horizontal;s.spacing=8;s.alignment = .center;return s}
    override func viewDidLoad(){super.viewDidLoad();view.backgroundColor=charcoal;sk.translatesAutoresizingMaskIntoConstraints=false;view.addSubview(sk)
        let safe=view.safeAreaLayoutGuide;NSLayoutConstraint.activate([sk.topAnchor.constraint(equalTo:view.topAnchor),sk.bottomAnchor.constraint(equalTo:view.bottomAnchor),sk.leadingAnchor.constraint(equalTo:view.leadingAnchor),sk.trailingAnchor.constraint(equalTo:view.trailingAnchor)])
        // Blueprint mode: no permanent overlays. Long press returns to title.
        let hold=UILongPressGestureRecognizer(target:self,action:#selector(returnToTitle(_:)))
        hold.minimumPressDuration=0.8
        hold.cancelsTouchesInView=true
        sk.addGestureRecognizer(hold)
        sk.accessibilityCustomActions=[UIAccessibilityCustomAction(name:"Return to title",target:self,selector:#selector(accessibleMenu))]
        portrait.contentMode = .scaleAspectFit;portrait.layer.magnificationFilter = .nearest;portrait.translatesAutoresizingMaskIntoConstraints=false;portrait.widthAnchor.constraint(equalToConstant:76).isActive=true;portrait.heightAnchor.constraint(equalToConstant:100).isActive=true
        speaker.font=serif(16,bold:true);speaker.textColor=cream;speaker.numberOfLines=0;dialogue.font=serif(16);dialogue.textColor=cream;dialogue.numberOfLines=0
        let words=UIStackView(arrangedSubviews:[speaker,dialogue]);words.axis = .vertical;words.spacing=9;words.setContentCompressionResistancePriority(.required,for:.vertical)
        nextButton.setTitle("Next",for:.normal);close.setTitle("Close",for:.normal)
        for (b,a) in [(nextButton,#selector(advance)),(close,#selector(dismissDialogue))] {b.tintColor=cream;b.titleLabel?.font=serif(15,bold:true);b.backgroundColor=charcoal;b.layer.cornerRadius=5;b.contentEdgeInsets=UIEdgeInsets(top:10,left:16,bottom:10,right:16);b.addTarget(self,action:a,for:.touchUpInside)}
        let actions=row([close,nextButton]);actions.distribution = .fillEqually
        panel.axis = .vertical;panel.spacing=12;panel.addArrangedSubview(row([portrait,words]));panel.addArrangedSubview(actions);panel.backgroundColor=forest;panel.layer.borderWidth=3;panel.layer.borderColor=gold.cgColor;panel.layer.cornerRadius=9;panel.isLayoutMarginsRelativeArrangement=true;panel.layoutMargins=UIEdgeInsets(top:12,left:12,bottom:12,right:12);panel.translatesAutoresizingMaskIntoConstraints=false;panel.isHidden=true;view.addSubview(panel)
        NSLayoutConstraint.activate([panel.leadingAnchor.constraint(equalTo:safe.leadingAnchor,constant:12),panel.trailingAnchor.constraint(equalTo:safe.trailingAnchor,constant:-12),panel.bottomAnchor.constraint(equalTo:safe.bottomAnchor,constant:-10)])
        scene.scaleMode = .resizeFill;scene.onStatus={[weak self] in self?.status.text=$0};scene.onDialogue={[weak self] in self?.show($0)};sk.preferredFramesPerSecond=60;sk.ignoresSiblingOrder=true;sk.presentScene(scene);refreshCount()
    }
    private func refreshCount(){count.text="LOCAL ARCHIVE · \((MemoryStore.shared.book.current?.visits ?? 0)) conversations"}
    private func show(_ id:Int){selected=id;line=0;portrait.image=UIImage(named:residents[id].asset);speaker.text=residents[id].name;dialogue.text=residents[id].lines[line];nextButton.setTitle("Next",for:.normal);panel.isHidden=false;_ = MemoryStore.shared.encounter(residents[id].name);refreshCount();UISelectionFeedbackGenerator().selectionChanged()}
    @objc private func advance(){guard let id=selected else{return};line+=1;if line>=residents[id].lines.count{dismissDialogue();return};dialogue.text=residents[id].lines[line];nextButton.setTitle(line==residents[id].lines.count-1 ? "Done" : "Next",for:.normal)}
    @objc private func dismissDialogue(){panel.isHidden=true;selected=nil;scene.closeDialogue()}
    @objc private func returnToTitle(_ hold:UILongPressGestureRecognizer){if hold.state == .began {openMenu()}}
    @objc private func accessibleMenu()->Bool{openMenu();return true}
    @objc private func openMenu(){guard let window=view.window else{return};sk.presentScene(nil);window.rootViewController=StartController()}
    @objc private func op(){dismissDialogue();scene.approach(0)}
    @objc private func saelis(){dismissDialogue();scene.approach(1)}
    @objc private func form(){dismissDialogue();scene.approach(2)}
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
        stack.addArrangedSubview(titleLabel("DEFACTO\nTOWN",38,true))
        stack.addArrangedSubview(titleLabel("myetechxo · FLOORPLAN R03.1",12,true))
        let art=UIImageView(image:UIImage(named:"preview.jpg"));art.contentMode = .scaleAspectFit;art.clipsToBounds=true
        art.layer.cornerRadius=8;art.backgroundColor=forest;art.layer.borderWidth=1;art.layer.borderColor=gold.cgColor
        art.heightAnchor.constraint(equalToConstant:205).isActive=true;stack.addArrangedSubview(art)
        configure(resumeButton,"Continue",#selector(resumeWorld));configure(newButton,"New World",#selector(createWorld))
        let archive=UIButton(type:.system);configure(archive,"SAELIS · Memory Archive",#selector(showArchive))
        stack.addArrangedSubview(resumeButton);stack.addArrangedSubview(newButton);stack.addArrangedSubview(archive)
        summary.font=serif(13);summary.textColor=cream;summary.numberOfLines=0;summary.textAlignment = .center
        stack.addArrangedSubview(summary)
        stack.addArrangedSubview(titleLabel("LOCAL WORLD · PRIVATE SAVE\nAI and automation connections not yet enabled",11))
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
