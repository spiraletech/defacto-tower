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
    Resident(name:"OP",role:"Software engineering",asset:"op",lines:["Welcome to Build Forge, Director. One solid foundation before a thousand features.","Every doorway and route should be deliberate. No walking through walls.","The native prototype keeps the engineering workstations outside this first playable slice."]),
    Resident(name:"SAELIS",role:"Memory & governance",asset:"saelis",lines:["Welcome home, Director. Memory first. Logic second.","Your visits are recorded locally. No external AI is connected to this town.","Verified progress is preserved. New ideas remain experiments until approved."]),
    Resident(name:"FORM",role:"Graphics & rendering",asset:"form",lines:["Main Avenue has a new autumn palette. Warm ochre, forest green and charcoal.","Our painterly isometric branch is separate from the Prime Human anatomy research.","Explore the street and plaza. The world is drawn from original layered sprites."])
]
private func texture(_ name:String)->SKTexture { let t=SKTexture(imageNamed:name); t.filteringMode = .nearest; return t }

final class TownScene: SKScene {
    private let world=SKNode(), eye=SKCameraNode()
    private var actor=SKSpriteNode(), npcs=[SKSpriteNode](), scenery=[SKSpriteNode]()
    private var last:TimeInterval=0, motion:TimeInterval=0, patrol:TimeInterval=0
    private var pending:Int?; private var talking:Int?; private var didStart=false
    private var targetMark:SKShapeNode?
    var onDialogue:((Int)->Void)?; var onStatus:((String)->Void)?
    private func p(_ x:Int32,_ y:Int32)->CGPoint { CGPoint(x:CGFloat(x-y)*44,y:-CGFloat(x+y)*22) }
    private func place(_ node:SKSpriteNode,_ x:Int32,_ y:Int32, animate:Bool){
        let point=p(x,y); node.zPosition=CGFloat(x+y)*10+5
        if animate {node.removeAction(forKey:"walk");node.run(.move(to:point,duration:0.18),withKey:"walk")} else {node.position=point}
    }
    override func didMove(to view:SKView){
        guard !didStart else{return};didStart=true
        backgroundColor=charcoal;addChild(world);addChild(eye);camera=eye
        let map=SKSpriteNode(texture:texture("ground"),size:CGSize(width:1100,height:720));map.position=CGPoint(x:0,y:-205);map.zPosition = -100;world.addChild(map)
        if let url=Bundle.main.url(forResource:"scenery",withExtension:"json"),let data=try? Data(contentsOf:url),let items=try? JSONDecoder().decode([Scenery].self,from:data){
            for item in items { let t=texture(item.name); let n=SKSpriteNode(texture:t);n.size=t.size();n.position=CGPoint(x:CGFloat(item.x),y:CGFloat(item.y));n.zPosition=CGFloat(item.depth)*10;world.addChild(n);scenery.append(n) }
        }
        town_reset()
        if let saved = MemoryStore.shared.book.current { _ = town_restore(Int32(clamping:saved.x), Int32(clamping:saved.y)) }
        _ = MemoryStore.shared.position(Int(town_x()), Int(town_y()))
        actor=makeActor("director");place(actor,town_x(),town_y(),animate:false)
        for i in residents.indices { let n=makeActor(residents[i].asset);place(n,town_npc_x(Int32(i)),town_npc_y(Int32(i)),animate:false);npcs.append(n) }
        fit();eye.position=CGPoint(x:actor.position.x*0.45,y:-230);onStatus?("Tap a street tile to walk · Tap a resident to talk")
    }
    private func makeActor(_ name:String)->SKSpriteNode {let n=SKSpriteNode(texture:texture(name),size:CGSize(width:64,height:86));n.anchorPoint=CGPoint(x:0.5,y:4.0/86.0);world.addChild(n);return n}
    private func fit(){eye.setScale(max(1.15,650/max(size.width,1)))}
    override func didChangeSize(_ oldSize:CGSize){super.didChangeSize(oldSize);if didStart{fit()}}
    func center(){eye.removeAllActions();eye.run(.move(to:CGPoint(x:actor.position.x*0.45,y:actor.position.y*0.35-130),duration:0.28))}
    func closeDialogue(){talking=nil;onStatus?("Tap a street tile to walk · Tap a resident to talk")}
    func approach(_ id:Int){
        guard didStart,residents.indices.contains(id) else{return};talking=nil;targetMark?.removeFromParent();pending=id
        if town_approach(Int32(id))==0 {pending=nil;onStatus?("No route to that resident");return}
        if town_near(Int32(id)) != 0 {open(id)} else {onStatus?("Walking to \(residents[id].name)…")}
    }
    private func open(_ id:Int){pending=nil;talking=id;targetMark?.removeFromParent();onDialogue?(id)}
    override func touchesEnded(_ touches:Set<UITouch>,with event:UIEvent?){
        guard didStart,talking==nil,let touch=touches.first else{return};let point=touch.location(in:world)
        for i in npcs.indices.sorted(by:{npcs[$0].zPosition>npcs[$1].zPosition}) {if npcs[i].contains(point){approach(i);return}}
        let xf=point.x/44, yf = -point.y/22;let x=Int32(((xf+yf)/2).rounded()),y=Int32(((yf-xf)/2).rounded());pending=nil
        targetMark?.removeFromParent(); if town_target(x,y)==0{onStatus?("That tile is blocked");return}
        let mark=SKShapeNode(ellipseOf:CGSize(width:43,height:20));mark.strokeColor=cream;mark.fillColor=gold.withAlphaComponent(0.18);mark.lineWidth=2;mark.position=p(x,y);mark.zPosition=CGFloat(x+y)*10+1;world.addChild(mark);targetMark=mark;onStatus?("Exploring Main Avenue")
    }
    override func update(_ currentTime:TimeInterval){
        guard didStart else{return};let dt=last==0 ? 0 : min(0.1,max(0,currentTime-last));last=currentTime
        guard talking==nil else{return};motion+=dt;patrol+=dt
        if motion>=0.20 {motion=0
            if town_step() != 0 {place(actor,town_x(),town_y(),animate:true);_ = MemoryStore.shared.position(Int(town_x()),Int(town_y()))}
            if town_has_path()==0 {targetMark?.removeFromParent();if let id=pending {if town_near(Int32(id)) != 0{open(id)}else{pending=nil;onStatus?("Resident moved. Tap to approach again.")}}}
        }
        if patrol>=2.1 {patrol=0;for i in npcs.indices where pending != i {if town_tick_npc(Int32(i)) != 0{place(npcs[i],town_npc_x(Int32(i)),town_npc_y(Int32(i)),animate:true)}}}
        if !eye.hasActions(){let goal=CGPoint(x:actor.position.x*0.55,y:actor.position.y*0.35-130);let f=CGFloat(min(1,dt*2.3));eye.position=CGPoint(x:eye.position.x+(goal.x-eye.position.x)*f,y:eye.position.y+(goal.y-eye.position.y)*f)}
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
        let title=label("DEFACTO TOWN",22,true), subtitle=label("HAKUI  /  SOUL · R02.3",11);let header=UIStackView(arrangedSubviews:[title,subtitle]);header.axis = .vertical;header.spacing=3;header.translatesAutoresizingMaskIntoConstraints=false;view.addSubview(header)
        let focus=row([button("Center",#selector(center)),button("Menu",#selector(openMenu))]);focus.translatesAutoresizingMaskIntoConstraints=false;view.addSubview(focus)
        NSLayoutConstraint.activate([header.topAnchor.constraint(equalTo:safe.topAnchor,constant:12),header.leadingAnchor.constraint(equalTo:safe.leadingAnchor,constant:16),focus.centerYAnchor.constraint(equalTo:header.centerYAnchor),focus.trailingAnchor.constraint(equalTo:safe.trailingAnchor,constant:-16),header.trailingAnchor.constraint(lessThanOrEqualTo:focus.leadingAnchor,constant:-8)])
        status.font=serif(12);status.textColor=cream;status.numberOfLines=2;count.font=serif(11);count.textColor=cream
        let staff=row([button("OP",#selector(op)),button("SAELIS",#selector(saelis)),button("FORM",#selector(form))]);staff.distribution = .fillEqually
        let info=UIStackView(arrangedSubviews:[status,count,staff]);info.axis = .vertical;info.spacing=8;info.layoutMargins=UIEdgeInsets(top:10,left:10,bottom:10,right:10);info.isLayoutMarginsRelativeArrangement=true;info.backgroundColor=forest;info.layer.borderWidth=2;info.layer.borderColor=gold.cgColor;info.layer.cornerRadius=8;info.translatesAutoresizingMaskIntoConstraints=false;view.addSubview(info)
        NSLayoutConstraint.activate([info.leadingAnchor.constraint(equalTo:safe.leadingAnchor,constant:12),info.trailingAnchor.constraint(equalTo:safe.trailingAnchor,constant:-12),info.bottomAnchor.constraint(equalTo:safe.bottomAnchor,constant:-10)])
        portrait.contentMode = .scaleAspectFit;portrait.layer.magnificationFilter = .nearest;portrait.translatesAutoresizingMaskIntoConstraints=false;portrait.widthAnchor.constraint(equalToConstant:76).isActive=true;portrait.heightAnchor.constraint(equalToConstant:100).isActive=true
        speaker.font=serif(16,bold:true);speaker.textColor=cream;speaker.numberOfLines=0;dialogue.font=serif(16);dialogue.textColor=cream;dialogue.numberOfLines=0
        let words=UIStackView(arrangedSubviews:[speaker,dialogue]);words.axis = .vertical;words.spacing=9;words.setContentCompressionResistancePriority(.required,for:.vertical)
        nextButton.setTitle("Next",for:.normal);close.setTitle("Close",for:.normal)
        for (b,a) in [(nextButton,#selector(advance)),(close,#selector(dismissDialogue))] {b.tintColor=cream;b.titleLabel?.font=serif(15,bold:true);b.backgroundColor=charcoal;b.layer.cornerRadius=5;b.contentEdgeInsets=UIEdgeInsets(top:10,left:16,bottom:10,right:16);b.addTarget(self,action:a,for:.touchUpInside)}
        let actions=row([close,nextButton]);actions.distribution = .fillEqually
        panel.axis = .vertical;panel.spacing=12;panel.addArrangedSubview(row([portrait,words]));panel.addArrangedSubview(actions);panel.backgroundColor=forest;panel.layer.borderWidth=3;panel.layer.borderColor=gold.cgColor;panel.layer.cornerRadius=9;panel.isLayoutMarginsRelativeArrangement=true;panel.layoutMargins=UIEdgeInsets(top:12,left:12,bottom:12,right:12);panel.translatesAutoresizingMaskIntoConstraints=false;panel.isHidden=true;view.addSubview(panel)
        NSLayoutConstraint.activate([panel.leadingAnchor.constraint(equalTo:info.leadingAnchor),panel.trailingAnchor.constraint(equalTo:info.trailingAnchor),panel.bottomAnchor.constraint(equalTo:info.bottomAnchor)])
        scene.scaleMode = .resizeFill;scene.onStatus={[weak self] in self?.status.text=$0};scene.onDialogue={[weak self] in self?.show($0)};sk.preferredFramesPerSecond=60;sk.ignoresSiblingOrder=true;sk.presentScene(scene);refreshCount()
    }
    private func refreshCount(){count.text="LOCAL ARCHIVE · \((MemoryStore.shared.book.current?.visits ?? 0)) conversations"}
    private func show(_ id:Int){selected=id;line=0;portrait.image=UIImage(named:residents[id].asset);speaker.text="\(residents[id].name) · \(residents[id].role)";dialogue.text=residents[id].lines[line];nextButton.setTitle("Next",for:.normal);panel.isHidden=false;_ = MemoryStore.shared.encounter(residents[id].name);refreshCount();UISelectionFeedbackGenerator().selectionChanged()}
    @objc private func advance(){guard let id=selected else{return};line+=1;if line>=residents[id].lines.count{dismissDialogue();return};dialogue.text=residents[id].lines[line];nextButton.setTitle(line==residents[id].lines.count-1 ? "Done" : "Next",for:.normal)}
    @objc private func dismissDialogue(){panel.isHidden=true;selected=nil;scene.closeDialogue()}
    @objc private func center(){scene.center()}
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
        stack.addArrangedSubview(titleLabel("HAKUI · SOUL R02.3",12,true))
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
        "World \(w.id) · \(formatter.string(from:w.created))\nPosition: \(w.x), \(w.y) · \(w.visits) encounters"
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
